#![windows_subsystem = "windows"]
mod delta;
mod install;
mod online;
mod patch;

use std::{
	cell::{
		Cell,
		RefCell,
	},
	fs,
	path::PathBuf,
	rc::Rc,
	sync::mpsc,
};

use anyhow::{
	Context,
	Result,
};
use native_windows_gui as ui;
use online::Release;

enum Action {
	Online(Release),
	Offline(PathBuf),
	Uninstall,
}
enum Done {
	List(Vec<Release>),
	Changed(&'static str),
}

#[derive(Default)]
struct Setup {
	window: ui::Window,
	label: ui::Label,
	choices: ui::ListBox<String>,
	next: ui::Button,
	back: ui::Button,
	notice: ui::Notice,
	releases: RefCell<Vec<Release>>,
	busy: Cell<bool>,
	result: RefCell<Option<mpsc::Receiver<Result<Done>>>>,
}

impl Setup {
	fn menu(&self) {
		self.releases.borrow_mut().clear();
		self.label.set_text("Choose an action");
		self.choices.set_collection(vec![
			"Install online from GitHub".into(),
			"Install offline from a release ZIP".into(),
			"Uninstall and restore original files".into(),
		]);
		self.choices.set_selection(Some(0));
		self.back.set_text("Cancel");
		self.choices.set_focus();
	}

	fn pick(&self, folder: bool) -> Result<Option<PathBuf>> {
		let mut picker = ui::FileDialog::default();
		let builder = ui::FileDialog::builder();
		if folder {
			builder
				.title("Select your Epic Battle Fantasy 5 installation folder")
				.action(ui::FileDialogAction::OpenDirectory)
		} else {
			builder
				.title("Select a trusted EBF5 Access release archive")
				.action(ui::FileDialogAction::Open)
				.filters("Release archive (*.zip)")
		}
		.build(&mut picker)?;
		if picker.run(Some(&self.window)) {
			Ok(Some(picker.get_selected_item()?.into()))
		} else {
			Ok(None)
		}
	}

	fn run(&self, label: &str, work: impl FnOnce() -> Result<Done> + Send + 'static) {
		self.busy.set(true);
		self.window.set_text(label);
		self.label.set_text(label);
		self.choices.set_enabled(false);
		self.next.set_enabled(false);
		self.back.set_enabled(false);
		let notice = self.notice.sender();
		let (tx, rx) = mpsc::channel();
		self.result.replace(Some(rx));
		std::thread::spawn(move || {
			let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(work))
				.unwrap_or_else(|_| Err(anyhow::anyhow!("Unexpected setup failure")));
			let _ = tx.send(result);
			notice.notice();
		});
	}

	fn choose(&self) -> Result<()> {
		let Some(i) = self.choices.selection() else {
			return Ok(());
		};
		let action = if self.releases.borrow().is_empty() {
			match i {
				0 => {
					self.run("Checking GitHub releases...", || {
						Ok(Done::List(online::releases()?))
					});
					return Ok(());
				}
				1 => match self.pick(false)? {
					Some(p) => Action::Offline(p),
					None => return Ok(()),
				},
				_ => Action::Uninstall,
			}
		} else {
			Action::Online(self.releases.borrow()[i].clone())
		};
		let mut root =
			PathBuf::from(r"C:\Program Files (x86)\Steam\steamapps\common\Epic Battle Fantasy 5");
		let verb = match &action {
			Action::Uninstall => "Restore the original game and remove EBF5 Access".to_string(),
			Action::Online(r) => format!("Install {}", r.label),
			Action::Offline(p) => format!(
				"Install from {}. Only continue if you trust this archive",
				p.display()
			),
		};
		loop {
			if root.join("Epic Battle Fantasy 5.exe").is_file() {
				let message = format!(
					"{verb}\n\n{}\n\nClose the game before continuing. \
					Choose Yes to continue, No to browse for another folder, or Cancel to go back.",
					root.display()
				);
				let choice = ui::modal_message(
					&self.window,
					&ui::MessageParams {
						title: "Confirm game folder",
						content: &message,
						buttons: ui::MessageButtons::YesNoCancel,
						icons: ui::MessageIcons::Question,
					},
				);
				match choice {
					ui::MessageChoice::Yes => break,
					ui::MessageChoice::No => {}
					_ => return Ok(()),
				}
			}
			let Some(path) = self.pick(true)? else {
				return Ok(());
			};
			anyhow::ensure!(
				path.join("Epic Battle Fantasy 5.exe").is_file(),
				"Game executable not found"
			);
			root = path;
		}
		let uninstall = matches!(action, Action::Uninstall);
		self.run(
			if uninstall {
				"Restoring original files..."
			} else {
				"Installing EBF5 Access..."
			},
			move || {
				let package = match action {
					Action::Uninstall => None,
					Action::Online(release) => Some(release.download()?),
					Action::Offline(path) => {
						anyhow::ensure!(
							fs::metadata(&path)?.len() <= 134217728,
							"Archive too large"
						);
						Some(fs::read(path)?)
					}
				};
				// Exclude a concurrent game launch while files are being replaced.
				// Open the launcher without truncating or writing any data.
				use std::os::windows::fs::OpenOptionsExt;
				let _guard = fs::OpenOptions::new()
					.read(true)
					.share_mode(0)
					.open(root.join("Epic Battle Fantasy 5.exe"))
					.context("Cannot lock the launcher. Close the game and retry")?;
				install::change(&root, package.as_deref())?;
				Ok(Done::Changed(if uninstall {
					"Original files restored. Your user settings and macros were kept."
				} else {
					"Installation complete. Launch Epic Battle Fantasy 5 from Steam."
				}))
			},
		);
		Ok(())
	}

	fn finish(&self) -> Result<()> {
		self.busy.set(false);
		self.window.set_text("EBF5 Access Setup");
		self.choices.set_enabled(true);
		self.next.set_enabled(true);
		self.back.set_enabled(true);
		self.menu();
		match self.result.take().context("Missing operation")?.recv()?? {
			Done::List(list) => {
				self.label.set_text("Choose a release");
				self.choices
					.set_collection(list.iter().map(|r| r.label.clone()).collect());
				self.releases.replace(list);
				self.choices.set_selection(Some(0));
				self.back.set_text("Back");
				self.choices.set_focus();
			}
			Done::Changed(message) => {
				ui::modal_info_message(&self.window, "EBF5 Access Setup", message);
			}
		}
		Ok(())
	}
}

fn start() -> Result<()> {
	ui::init()?;
	ui::Font::set_global_family("Segoe UI")?;
	let mut a = Setup::default();
	ui::Window::builder()
		.title("EBF5 Access Setup")
		.size((480, 300))
		.center(true)
		.flags(ui::WindowFlags::WINDOW | ui::WindowFlags::VISIBLE)
		.build(&mut a.window)?;
	ui::Label::builder()
		.parent(&a.window)
		.position((16, 12))
		.size((448, 26))
		.build(&mut a.label)?;
	ui::ListBox::builder()
		.parent(&a.window)
		.position((16, 42))
		.size((448, 196))
		.build(&mut a.choices)?;
	ui::Button::builder()
		.parent(&a.window)
		.position((228, 248))
		.size((112, 34))
		.text("Next")
		.build(&mut a.next)?;
	ui::Button::builder()
		.parent(&a.window)
		.position((352, 248))
		.size((112, 34))
		.text("Cancel")
		.build(&mut a.back)?;
	a.notice = ui::Notice::create(&a.window)?;
	a.menu();
	let app = Rc::new(a);
	let a = app.clone();
	let handler = ui::full_bind_event_handler(&app.window.handle, move |event, data, handle| {
		use ui::Event::*;
		if event == OnWindowClose {
			if a.busy.get() {
				if let ui::EventData::OnWindowClose(d) = data {
					d.close(false);
				}
			} else {
				ui::stop_thread_dispatch()
			}
			return;
		}
		let result = if event == OnNotice && handle == a.notice {
			a.finish()
		} else if a.busy.get() {
			return;
		} else if event == OnKeyEsc
			|| (event == OnKeyEnter && a.back.focus())
			|| (event == OnButtonClick && handle == a.back)
			|| (event == OnKeyPress && data.on_key() == 27)
		{
			if a.releases.borrow().is_empty() {
				ui::stop_thread_dispatch()
			} else {
				a.menu()
			}
			return;
		} else if event == OnKeyEnter
			|| (event == OnButtonClick && handle == a.next)
			|| event == OnListBoxDoubleClick
			|| (event == OnKeyPress && handle == a.choices && data.on_key() == 13)
		{
			a.choose()
		} else {
			return;
		};
		if let Err(e) = result {
			ui::modal_error_message(&a.window, "Setup failed", &format!("{e:#}"));
		}
	});
	ui::dispatch_thread_events();
	ui::unbind_event_handler(&handler);
	Ok(())
}
fn main() {
	if let Err(e) = start() {
		ui::error_message("EBF5 Access Setup", &format!("{e:#}"));
	}
}
