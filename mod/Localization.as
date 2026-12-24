package {
    // Keys match Options constants. The order of the language buttons differs
    // from the numeric IDs, especially for the East Asian languages.
    public class Localization {
        private static const messages:Object = {
            ENGLISH: {
                "movement":"Movement", "pages":"Pages", "openPage":"Open the {0} page",
                "overworld.north":"Move north", "overworld.south":"Move south",
                "overworld.east":"Move east", "overworld.west":"Move west",
                "overworld.interact":"Interact with the object in front of you",
                "Enter":"Enter", "Escape":"Escape", "Home":"Home", "End":"End", "Shift":"Shift", "Ctrl":"Ctrl",
                "Alt":"Alt", "Page Up":"Page Up", "Page Down":"Page Down", "Delete":"Delete",
                "Insert":"Insert", "Backspace":"Backspace", "Tab":"Tab", "Caps Lock":"Caps Lock", "Num":"Num",
                "Pause":"Pause", "Num Lock":"Num Lock", "Scroll Lock":"Scroll Lock",
                "bindings":"Key Bindings", "about":"About", "global":"Global",
                "dialogues":"Dialogues", "dialogue.advance":"Advance dialogue", "dialogue.repeat":"Announce last dialogue piece",
                "dialogue.line":"{0}: {1}",
                "menus":"Menus and menu-like screens", "combat":"Combat", "overworld":"Overworld",
                "inventory":"Inventory", "reset":"Reset all hotkeys", "ui.activate":"Activate / Confirm",
                "ui.back":"Cancel / Go back", "navigation":"Menu navigation", "ui.down":"Next item",
                "ui.up":"Previous item", "ui.first":"First item", "ui.last":"Last item", "sliders":"Sliders",
                "ui.right":"Increase", "ui.left":"Decrease", "ui.fineRight":"Nudge up",
                "ui.fineLeft":"Nudge down", "homepage":"Open homepage", "version":"Version: {0}",
                "empty":"No actions available", "unbound":"Unbound", "binding":"{0}: {1}",
                "press":"Press a key or key combination for {0}",
                "confirm":"{0}. Press Enter to confirm or Esc to cancel.",
                "conflict":"{0} will unbind {1}. Press Enter to confirm or Esc to cancel.",
                "restored":"All hotkeys reset.", "saveError":"Could not save hotkeys.",
                "recovery":"Using default keys in the mod menu.", "down":"Arrow down", "up":"Arrow up",
                "right":"Arrow right", "left":"Arrow left", "space":"Space", "key":"Key {0}",
                button:"button", checkbox:"checkbox", slider:"slider", picker:"picker",
                checked:"Checked", unchecked:"Unchecked", skipIntro:"Skip intro",
                locked:"locked", unlocked:"unlocked", position:"{current} of {total}"
            },
            SPANISH: {
                "movement":"Movimiento", "pages":"Páginas", "openPage":"Abrir la página de {0}",
                "overworld.north":"Moverse al norte", "overworld.south":"Moverse al sur",
                "overworld.east":"Moverse al este", "overworld.west":"Moverse al oeste",
                "overworld.interact":"Interactuar con el objeto que tienes delante",
                "Enter":"Enter", "Escape":"Escape", "Home":"Inicio", "End":"Fin", "Shift":"Mayús",
                "Ctrl":"Ctrl", "Alt":"Alt", "Page Up":"Re Pág", "Page Down":"Av Pág", "Delete":"Suprimir",
                "Insert":"Insertar", "Backspace":"Retroceso", "Tab":"Tabulador", "Caps Lock":"Bloq Mayús",
                "Num":"Num", "Pause":"Pausa", "Num Lock":"Bloq Num", "Scroll Lock":"Bloq Despl",
                "bindings":"Asignación de teclas", "about":"Acerca de", "global":"Global",
                "dialogues":"Diálogos", "dialogue.advance":"Avanzar en el diálogo", "dialogue.repeat":"Repetir la última intervención",
                "dialogue.line":"{0}: {1}",
                "menus":"Menús y pantallas similares", "combat":"Combate", "overworld":"Mundo",
                "inventory":"Inventario", "reset":"Restablecer todos los atajos",
                "ui.activate":"Activar / Confirmar", "ui.back":"Cancelar / Volver",
                "navigation":"Navegación por menús", "ui.down":"Elemento siguiente",
                "ui.up":"Elemento anterior", "ui.first":"Primer elemento", "ui.last":"Último elemento",
                "sliders":"Controles deslizantes", "ui.right":"Aumentar", "ui.left":"Disminuir",
                "ui.fineRight":"Aumentar un poco", "ui.fineLeft":"Disminuir un poco",
                "homepage":"Abrir página principal", "version":"Versión: {0}",
                "empty":"No hay acciones disponibles", "unbound":"Sin asignar", "binding":"{0}: {1}",
                "press":"Pulsa una tecla o combinación para {0}",
                "confirm":"{0}. Pulsa Enter para confirmar o Esc para cancelar.",
                "conflict":"{0} dejará sin tecla a {1}. Pulsa Enter para confirmar o Esc para cancelar.",
                "restored":"Se restablecieron todos los atajos.",
                "saveError":"No se pudieron guardar los atajos.",
                "recovery":"El menú del mod usa las teclas predeterminadas.", "down":"Flecha abajo",
                "up":"Flecha arriba", "right":"Flecha derecha", "left":"Flecha izquierda", "space":"Espacio",
                "key":"Tecla {0}",
                button:"botón", checkbox:"casilla de verificación", slider:"control deslizante", picker:"selector",
                checked:"Marcada", unchecked:"Desmarcada", skipIntro:"Saltar introducción",
                locked:"bloqueada", unlocked:"desbloqueada", position:"{current} de {total}"
            },
            PORTUGUESE: {
                "movement":"Movimento", "pages":"Páginas", "openPage":"Abrir a página de {0}",
                "overworld.north":"Mover para o norte", "overworld.south":"Mover para o sul",
                "overworld.east":"Mover para o leste", "overworld.west":"Mover para o oeste",
                "overworld.interact":"Interagir com o objeto à sua frente",
                "Enter":"Enter", "Escape":"Escape", "Home":"Home", "End":"End", "Shift":"Shift", "Ctrl":"Ctrl",
                "Alt":"Alt", "Page Up":"Página acima", "Page Down":"Página abaixo", "Delete":"Excluir",
                "Insert":"Inserir", "Backspace":"Retrocesso", "Tab":"Tab", "Caps Lock":"Caps Lock",
                "Num":"Num", "Pause":"Pausa", "Num Lock":"Num Lock", "Scroll Lock":"Scroll Lock",
                "bindings":"Atalhos de teclado", "about":"Sobre", "global":"Global",
                "dialogues":"Diálogos", "dialogue.advance":"Avançar no diálogo", "dialogue.repeat":"Repetir a última fala",
                "dialogue.line":"{0}: {1}",
                "menus":"Menus e telas semelhantes", "combat":"Combate", "overworld":"Mapa do mundo",
                "inventory":"Inventário", "reset":"Restaurar todos os atalhos",
                "ui.activate":"Ativar / Confirmar", "ui.back":"Cancelar / Voltar",
                "navigation":"Navegação nos menus", "ui.down":"Próximo item", "ui.up":"Item anterior",
                "ui.first":"Primeiro item", "ui.last":"Último item", "sliders":"Controles deslizantes",
                "ui.right":"Aumentar", "ui.left":"Diminuir", "ui.fineRight":"Aumentar um pouco",
                "ui.fineLeft":"Diminuir um pouco", "homepage":"Abrir página inicial", "version":"Versão: {0}",
                "empty":"Nenhuma ação disponível", "unbound":"Sem atalho", "binding":"{0}: {1}",
                "press":"Pressione uma tecla ou combinação para {0}",
                "confirm":"{0}. Pressione Enter para confirmar ou Esc para cancelar.",
                "conflict":"{0} removerá o atalho de {1}. Pressione Enter para confirmar ou Esc para cancelar.",
                "restored":"Todos os atalhos foram restaurados.",
                "saveError":"Não foi possível salvar os atalhos.",
                "recovery":"O menu do mod usa as teclas padrão.", "down":"Seta para baixo",
                "up":"Seta para cima", "right":"Seta para a direita", "left":"Seta para a esquerda",
                "space":"Espaço", "key":"Tecla {0}",
                button:"botão", checkbox:"caixa de seleção", slider:"controle deslizante", picker:"seletor",
                checked:"Marcada", unchecked:"Desmarcada", skipIntro:"Pular introdução",
                locked:"bloqueada", unlocked:"desbloqueada", position:"{current} de {total}"
            },
            FRENCH: {
                "movement":"Déplacements", "pages":"Pages", "openPage":"Ouvrir la page « {0} »",
                "overworld.north":"Aller vers le nord", "overworld.south":"Aller vers le sud",
                "overworld.east":"Aller vers l’est", "overworld.west":"Aller vers l’ouest",
                "overworld.interact":"Interagir avec l’objet devant vous",
                "Enter":"Entrée", "Escape":"Échap", "Home":"Début", "End":"Fin", "Shift":"Maj", "Ctrl":"Ctrl",
                "Alt":"Alt", "Page Up":"Page précédente", "Page Down":"Page suivante", "Delete":"Supprimer",
                "Insert":"Insérer", "Backspace":"Retour arrière", "Tab":"Tabulation", "Caps Lock":"Verr Maj",
                "Num":"Pavé numérique", "Pause":"Pause", "Num Lock":"Verr Num", "Scroll Lock":"Arrêt défil",
                "bindings":"Raccourcis clavier", "about":"À propos", "global":"Global",
                "dialogues":"Dialogues", "dialogue.advance":"Avancer dans le dialogue", "dialogue.repeat":"Répéter la dernière réplique",
                "dialogue.line":"{0}: {1}",
                "menus":"Menus et écrans similaires", "combat":"Combat", "overworld":"Carte du monde",
                "inventory":"Inventaire", "reset":"Réinitialiser tous les raccourcis",
                "ui.activate":"Activer / Confirmer", "ui.back":"Annuler / Retour",
                "navigation":"Navigation dans les menus", "ui.down":"Élément suivant",
                "ui.up":"Élément précédent", "ui.first":"Premier élément", "ui.last":"Dernier élément",
                "sliders":"Curseurs", "ui.right":"Augmenter", "ui.left":"Diminuer",
                "ui.fineRight":"Augmenter légèrement", "ui.fineLeft":"Diminuer légèrement",
                "homepage":"Ouvrir la page d’accueil", "version":"Version : {0}",
                "empty":"Aucune action disponible", "unbound":"Non attribué", "binding":"{0} : {1}",
                "press":"Appuyez sur une touche ou une combinaison pour {0}",
                "confirm":"{0}. Appuyez sur Entrée pour confirmer ou Échap pour annuler.",
                "conflict":"{0} supprimera le raccourci de {1}. Appuyez sur Entrée pour confirmer ou Échap pour annuler.",
                "restored":"Tous les raccourcis ont été réinitialisés.",
                "saveError":"Impossible d’enregistrer les raccourcis.",
                "recovery":"Le menu du mod utilise les touches par défaut.", "down":"Flèche bas",
                "up":"Flèche haut", "right":"Flèche droite", "left":"Flèche gauche", "space":"Espace",
                "key":"Touche {0}",
                button:"bouton", checkbox:"case à cocher", slider:"curseur", picker:"sélecteur",
                checked:"Cochée", unchecked:"Décochée", skipIntro:"Passer l’introduction",
                locked:"verrouillée", unlocked:"déverrouillée", position:"{current} sur {total}"
            },
            GERMAN: {
                "movement":"Bewegung", "pages":"Seiten", "openPage":"Seite „{0}“ öffnen",
                "overworld.north":"Nach Norden gehen", "overworld.south":"Nach Süden gehen",
                "overworld.east":"Nach Osten gehen", "overworld.west":"Nach Westen gehen",
                "overworld.interact":"Mit dem Objekt vor dir interagieren",
                "Enter":"Enter", "Escape":"Escape", "Home":"Pos1", "End":"Ende", "Shift":"Umschalt",
                "Ctrl":"Strg", "Alt":"Alt", "Page Up":"Bild auf", "Page Down":"Bild ab", "Delete":"Entfernen",
                "Insert":"Einfügen", "Backspace":"Rücktaste", "Tab":"Tabulator", "Caps Lock":"Feststelltaste",
                "Num":"Num", "Pause":"Pause", "Num Lock":"Num-Taste", "Scroll Lock":"Rollen",
                "bindings":"Tastenbelegung", "about":"Über die Mod", "global":"Global",
                "dialogues":"Dialoge", "dialogue.advance":"Dialog fortsetzen", "dialogue.repeat":"Letzten Dialogabschnitt vorlesen",
                "dialogue.line":"{0}: {1}",
                "menus":"Menüs und ähnliche Bildschirme", "combat":"Kampf", "overworld":"Oberwelt",
                "inventory":"Inventar", "reset":"Alle Tastenkürzel zurücksetzen",
                "ui.activate":"Aktivieren / Bestätigen", "ui.back":"Abbrechen / Zurück",
                "navigation":"Menünavigation", "ui.down":"Nächster Eintrag", "ui.up":"Vorheriger Eintrag",
                "ui.first":"Erster Eintrag", "ui.last":"Letzter Eintrag", "sliders":"Schieberegler",
                "ui.right":"Erhöhen", "ui.left":"Verringern", "ui.fineRight":"Leicht erhöhen",
                "ui.fineLeft":"Leicht verringern", "homepage":"Homepage öffnen", "version":"Version: {0}",
                "empty":"Keine Aktionen verfügbar", "unbound":"Nicht belegt", "binding":"{0}: {1}",
                "press":"Drücke eine Taste oder Tastenkombination für {0}",
                "confirm":"{0}. Mit Enter bestätigen oder mit Esc abbrechen.",
                "conflict":"{0} entfernt die Belegung für {1}. Mit Enter bestätigen oder mit Esc abbrechen.",
                "restored":"Alle Tastenkürzel zurückgesetzt.",
                "saveError":"Tastenkürzel konnten nicht gespeichert werden.",
                "recovery":"Im Mod-Menü gilt die Standardbelegung.", "down":"Pfeil nach unten",
                "up":"Pfeil nach oben", "right":"Pfeil nach rechts", "left":"Pfeil nach links",
                "space":"Leertaste", "key":"Taste {0}",
                button:"Schaltfläche", checkbox:"Kontrollkästchen", slider:"Schieberegler", picker:"Auswahlliste",
                checked:"Aktiviert", unchecked:"Deaktiviert", skipIntro:"Intro überspringen",
                locked:"gesperrt", unlocked:"freigeschaltet", position:"{current} von {total}"
            },
            POLISH: {
                "movement":"Poruszanie się", "pages":"Strony", "openPage":"Otwórz stronę „{0}”",
                "overworld.north":"Idź na północ", "overworld.south":"Idź na południe",
                "overworld.east":"Idź na wschód", "overworld.west":"Idź na zachód",
                "overworld.interact":"Wejdź w interakcję z obiektem przed sobą",
                "Enter":"Enter", "Escape":"Escape", "Home":"Home", "End":"End", "Shift":"Shift", "Ctrl":"Ctrl",
                "Alt":"Alt", "Page Up":"Page Up", "Page Down":"Page Down", "Delete":"Delete",
                "Insert":"Insert", "Backspace":"Backspace", "Tab":"Tab", "Caps Lock":"Caps Lock", "Num":"Num",
                "Pause":"Pauza", "Num Lock":"Num Lock", "Scroll Lock":"Scroll Lock",
                "bindings":"Przypisania klawiszy", "about":"O modyfikacji", "global":"Globalne",
                "dialogues":"Dialogi", "dialogue.advance":"Przejdź do następnej kwestii", "dialogue.repeat":"Powtórz ostatnią kwestię",
                "dialogue.line":"{0}: {1}",
                "menus":"Menu i podobne ekrany", "combat":"Walka", "overworld":"Mapa świata",
                "inventory":"Ekwipunek", "reset":"Przywróć wszystkie skróty",
                "ui.activate":"Aktywuj / Potwierdź", "ui.back":"Anuluj / Wróć",
                "navigation":"Poruszanie się po menu", "ui.down":"Następny element",
                "ui.up":"Poprzedni element", "ui.first":"Pierwszy element", "ui.last":"Ostatni element",
                "sliders":"Suwaki", "ui.right":"Zwiększ", "ui.left":"Zmniejsz",
                "ui.fineRight":"Zwiększ nieznacznie", "ui.fineLeft":"Zmniejsz nieznacznie",
                "homepage":"Otwórz stronę główną", "version":"Wersja: {0}", "empty":"Brak dostępnych akcji",
                "unbound":"Nieprzypisany", "binding":"{0}: {1}",
                "press":"Naciśnij klawisz lub kombinację klawiszy dla akcji {0}",
                "confirm":"{0}. Naciśnij Enter, aby potwierdzić, lub Esc, aby anulować.",
                "conflict":"{0} usunie skrót akcji {1}. Naciśnij Enter, aby potwierdzić, lub Esc, aby anulować.",
                "restored":"Przywrócono wszystkie skróty.", "saveError":"Nie udało się zapisać skrótów.",
                "recovery":"Menu modyfikacji używa domyślnych klawiszy.", "down":"Strzałka w dół",
                "up":"Strzałka w górę", "right":"Strzałka w prawo", "left":"Strzałka w lewo", "space":"Spacja",
                "key":"Klawisz {0}",
                button:"przycisk", checkbox:"pole wyboru", slider:"suwak", picker:"lista wyboru",
                checked:"Zaznaczone", unchecked:"Niezaznaczone", skipIntro:"Pomiń intro",
                locked:"zablokowany", unlocked:"odblokowany", position:"{current} z {total}"
            },
            RUSSIAN: {
                "movement":"Движение", "pages":"Страницы", "openPage":"Открыть страницу «{0}»",
                "overworld.north":"Идти на север", "overworld.south":"Идти на юг",
                "overworld.east":"Идти на восток", "overworld.west":"Идти на запад",
                "overworld.interact":"Взаимодействовать с объектом перед собой",
                "Enter":"Ввод", "Escape":"Escape", "Home":"Home", "End":"End", "Shift":"Shift", "Ctrl":"Ctrl",
                "Alt":"Alt", "Page Up":"Страница вверх", "Page Down":"Страница вниз", "Delete":"Delete",
                "Insert":"Insert", "Backspace":"Backspace", "Tab":"Tab", "Caps Lock":"Caps Lock",
                "Num":"Цифровой блок", "Pause":"Пауза", "Num Lock":"Num Lock", "Scroll Lock":"Scroll Lock",
                "bindings":"Назначение клавиш", "about":"О моде", "global":"Глобальные",
                "dialogues":"Диалоги", "dialogue.advance":"Продолжить диалог", "dialogue.repeat":"Повторить последнюю реплику",
                "dialogue.line":"{0}: {1}",
                "menus":"Меню и похожие экраны", "combat":"Бой", "overworld":"Карта мира",
                "inventory":"Инвентарь", "reset":"Сбросить все сочетания клавиш",
                "ui.activate":"Активировать / Подтвердить", "ui.back":"Отменить / Назад",
                "navigation":"Навигация по меню", "ui.down":"Следующий пункт", "ui.up":"Предыдущий пункт",
                "ui.first":"Первый пункт", "ui.last":"Последний пункт", "sliders":"Ползунки",
                "ui.right":"Увеличить", "ui.left":"Уменьшить", "ui.fineRight":"Немного увеличить",
                "ui.fineLeft":"Немного уменьшить", "homepage":"Открыть домашнюю страницу",
                "version":"Версия: {0}", "empty":"Нет доступных действий", "unbound":"Не назначено",
                "binding":"{0}: {1}", "press":"Нажмите клавишу или сочетание клавиш для действия «{0}»",
                "confirm":"{0}. Enter для подтверждения, Esc для отмены.",
                "conflict":"{0} снимет назначение для действия «{1}». Enter для подтверждения, Esc для отмены.",
                "restored":"Все сочетания клавиш сброшены.",
                "saveError":"Не удалось сохранить сочетания клавиш.",
                "recovery":"В меню мода используются стандартные клавиши.", "down":"Стрелка вниз",
                "up":"Стрелка вверх", "right":"Стрелка вправо", "left":"Стрелка влево", "space":"Пробел",
                "key":"Клавиша {0}",
                button:"кнопка", checkbox:"флажок", slider:"ползунок", picker:"список выбора",
                checked:"Установлен", unchecked:"Снят", skipIntro:"Пропустить вступление",
                locked:"заблокирована", unlocked:"разблокирована", position:"{current} из {total}"
            },
            CHIN_SIMP: {
                "movement":"移动", "pages":"页面", "openPage":"打开“{0}”页面",
                "overworld.north":"向北移动", "overworld.south":"向南移动",
                "overworld.east":"向东移动", "overworld.west":"向西移动",
                "overworld.interact":"与面前的物体互动",
                "Enter":"回车", "Escape":"退出键", "Home":"行首", "End":"行尾", "Shift":"Shift", "Ctrl":"Ctrl",
                "Alt":"Alt", "Page Up":"向上翻页", "Page Down":"向下翻页", "Delete":"删除", "Insert":"插入",
                "Backspace":"退格", "Tab":"制表键", "Caps Lock":"大写锁定", "Num":"小键盘", "Pause":"暂停",
                "Num Lock":"数字锁定", "Scroll Lock":"滚动锁定",
                "dialogues":"对话", "dialogue.advance":"继续对话", "dialogue.repeat":"重读上一段对话",
                "dialogue.line":"{0}：{1}",
                "bindings":"按键绑定", "about":"关于", "global":"全局", "menus":"菜单和类似界面", "combat":"战斗",
                "overworld":"世界地图", "inventory":"物品栏", "reset":"重置所有快捷键", "ui.activate":"激活 / 确认",
                "ui.back":"取消 / 返回", "navigation":"菜单导航", "ui.down":"下一项", "ui.up":"上一项", "ui.first":"第一项",
                "ui.last":"最后一项", "sliders":"滑块", "ui.right":"增加", "ui.left":"减少", "ui.fineRight":"微增",
                "ui.fineLeft":"微减", "homepage":"打开主页", "version":"版本：{0}", "empty":"暂无可用操作", "unbound":"未绑定",
                "binding":"{0}：{1}", "press":"请为“{0}”按下按键或组合键", "confirm":"{0}。按回车确认，按 Esc 取消。",
                "conflict":"使用 {0} 将解除“{1}”的绑定。按回车确认，按 Esc 取消。", "restored":"已重置所有快捷键。",
                "saveError":"无法保存快捷键。", "recovery":"模组菜单使用默认按键。", "down":"向下箭头", "up":"向上箭头", "right":"向右箭头",
                "left":"向左箭头", "space":"空格", "key":"按键 {0}",
                button:"按钮", checkbox:"复选框", slider:"滑块", picker:"选择器",
                checked:"已选中", unchecked:"未选中", skipIntro:"跳过开场动画",
                locked:"未解锁", unlocked:"已解锁", position:"第{current}项，共{total}项"
            },
            CHIN_TRAD: {
                "movement":"移動", "pages":"頁面", "openPage":"開啟「{0}」頁面",
                "overworld.north":"向北移動", "overworld.south":"向南移動",
                "overworld.east":"向東移動", "overworld.west":"向西移動",
                "overworld.interact":"與面前的物件互動",
                "Enter":"Enter", "Escape":"Esc", "Home":"Home", "End":"End", "Shift":"Shift", "Ctrl":"Ctrl",
                "Alt":"Alt", "Page Up":"上一頁", "Page Down":"下一頁", "Delete":"刪除", "Insert":"插入",
                "Backspace":"退格", "Tab":"Tab", "Caps Lock":"大寫鎖定", "Num":"數字鍵盤", "Pause":"暫停",
                "Num Lock":"數字鎖定", "Scroll Lock":"捲動鎖定",
                "dialogues":"對話", "dialogue.advance":"繼續對話", "dialogue.repeat":"重讀上一段對話",
                "dialogue.line":"{0}：{1}",
                "bindings":"按鍵綁定", "about":"關於", "global":"全域", "menus":"選單和類似畫面", "combat":"戰鬥",
                "overworld":"世界地圖", "inventory":"物品欄", "reset":"重設所有快速鍵", "ui.activate":"啟用 / 確認",
                "ui.back":"取消 / 返回", "navigation":"選單導覽", "ui.down":"下一項", "ui.up":"上一項", "ui.first":"第一項",
                "ui.last":"最後一項", "sliders":"滑桿", "ui.right":"增加", "ui.left":"減少", "ui.fineRight":"微增",
                "ui.fineLeft":"微減", "homepage":"開啟首頁", "version":"版本：{0}", "empty":"目前沒有可用的操作",
                "unbound":"未綁定", "binding":"{0}：{1}", "press":"請為「{0}」按下按鍵或組合鍵",
                "confirm":"{0}。按 Enter 確認，按 Esc 取消。", "conflict":"使用 {0} 將解除「{1}」的綁定。按 Enter 確認，按 Esc 取消。",
                "restored":"已重設所有快速鍵。", "saveError":"無法儲存快速鍵。", "recovery":"模組選單使用預設按鍵。", "down":"向下箭頭",
                "up":"向上箭頭", "right":"向右箭頭", "left":"向左箭頭", "space":"空白鍵", "key":"按鍵 {0}",
                button:"按鈕", checkbox:"核取方塊", slider:"滑桿", picker:"選擇器",
                checked:"已勾選", unchecked:"未勾選", skipIntro:"跳過開場動畫",
                locked:"未解鎖", unlocked:"已解鎖", position:"第{current}項，共{total}項"
            },
            VIETNAMESE: {
                "movement":"Di chuyển", "pages":"Trang", "openPage":"Mở trang {0}",
                "overworld.north":"Đi về phía bắc", "overworld.south":"Đi về phía nam",
                "overworld.east":"Đi về phía đông", "overworld.west":"Đi về phía tây",
                "overworld.interact":"Tương tác với vật trước mặt",
                "Enter":"Enter", "Escape":"Escape", "Home":"Home", "End":"End", "Shift":"Shift", "Ctrl":"Ctrl",
                "Alt":"Alt", "Page Up":"Lên trang", "Page Down":"Xuống trang", "Delete":"Delete",
                "Insert":"Insert", "Backspace":"Backspace", "Tab":"Tab", "Caps Lock":"Caps Lock",
                "Num":"Phím số", "Pause":"Tạm dừng", "Num Lock":"Num Lock", "Scroll Lock":"Scroll Lock",
                "bindings":"Gán phím", "about":"Giới thiệu", "global":"Toàn cục",
                "dialogues":"Hội thoại", "dialogue.advance":"Tiếp tục hội thoại", "dialogue.repeat":"Đọc lại lời thoại vừa rồi",
                "dialogue.line":"{0}: {1}",
                "menus":"Menu và các màn hình tương tự", "combat":"Chiến đấu", "overworld":"Bản đồ thế giới",
                "inventory":"Túi đồ", "reset":"Đặt lại tất cả phím tắt", "ui.activate":"Kích hoạt / Xác nhận",
                "ui.back":"Hủy / Quay lại", "navigation":"Điều hướng menu", "ui.down":"Mục tiếp theo",
                "ui.up":"Mục trước", "ui.first":"Mục đầu tiên", "ui.last":"Mục cuối cùng",
                "sliders":"Thanh trượt", "ui.right":"Tăng", "ui.left":"Giảm", "ui.fineRight":"Tăng nhẹ",
                "ui.fineLeft":"Giảm nhẹ", "homepage":"Mở trang chủ", "version":"Phiên bản: {0}",
                "empty":"Chưa có thao tác nào", "unbound":"Chưa gán", "binding":"{0}: {1}",
                "press":"Nhấn một phím hoặc tổ hợp phím cho thao tác {0}",
                "confirm":"{0}. Nhấn Enter để xác nhận hoặc Esc để hủy.",
                "conflict":"{0} sẽ bỏ gán phím cho thao tác {1}. Nhấn Enter để xác nhận hoặc Esc để hủy.",
                "restored":"Đã đặt lại tất cả phím tắt.", "saveError":"Không thể lưu phím tắt.",
                "recovery":"Menu bản mod dùng các phím mặc định.", "down":"Mũi tên xuống", "up":"Mũi tên lên",
                "right":"Mũi tên phải", "left":"Mũi tên trái", "space":"Dấu cách", "key":"Phím {0}",
                button:"nút", checkbox:"hộp kiểm", slider:"thanh trượt", picker:"danh sách lựa chọn",
                checked:"Đã chọn", unchecked:"Chưa chọn", skipIntro:"Bỏ qua đoạn mở đầu",
                locked:"chưa mở khóa", unlocked:"đã mở khóa", position:"{current} trên {total}"
            },
            KOREAN: {
                "movement":"이동", "pages":"페이지", "openPage":"{0} 페이지 열기",
                "overworld.north":"북쪽으로 이동", "overworld.south":"남쪽으로 이동",
                "overworld.east":"동쪽으로 이동", "overworld.west":"서쪽으로 이동",
                "overworld.interact":"앞에 있는 물체와 상호작용",
                "Enter":"엔터", "Escape":"이스케이프", "Home":"홈", "End":"엔드", "Shift":"시프트", "Ctrl":"컨트롤",
                "Alt":"알트", "Page Up":"페이지 업", "Page Down":"페이지 다운", "Delete":"딜리트", "Insert":"인서트",
                "Backspace":"백스페이스", "Tab":"탭", "Caps Lock":"캡스 락", "Num":"숫자 패드", "Pause":"일시 정지",
                "Num Lock":"넘 락", "Scroll Lock":"스크롤 락",
                "dialogues":"대화", "dialogue.advance":"대화 진행", "dialogue.repeat":"마지막 대사 다시 읽기",
                "dialogue.line":"{0}: {1}",
                "bindings":"키 설정", "about":"정보", "global":"전역", "menus":"메뉴 및 유사 화면", "combat":"전투",
                "overworld":"필드", "inventory":"인벤토리", "reset":"모든 단축키 초기화", "ui.activate":"활성화 / 확인",
                "ui.back":"취소 / 뒤로", "navigation":"메뉴 탐색", "ui.down":"다음 항목", "ui.up":"이전 항목",
                "ui.first":"첫 항목", "ui.last":"마지막 항목", "sliders":"슬라이더", "ui.right":"증가", "ui.left":"감소",
                "ui.fineRight":"조금 증가", "ui.fineLeft":"조금 감소", "homepage":"홈페이지 열기", "version":"버전: {0}",
                "empty":"사용 가능한 동작 없음", "unbound":"미지정", "binding":"{0}: {1}",
                "press":"{0}에 사용할 키 또는 키 조합을 누르세요", "confirm":"{0}. Enter로 확인하거나 Esc로 취소하세요.",
                "conflict":"{0}을 사용하면 {1}의 키 지정이 해제됩니다. Enter로 확인하거나 Esc로 취소하세요.",
                "restored":"모든 단축키를 초기화했습니다.", "saveError":"단축키를 저장할 수 없습니다.",
                "recovery":"모드 메뉴에서는 기본 키를 사용합니다.", "down":"아래쪽 화살표", "up":"위쪽 화살표", "right":"오른쪽 화살표",
                "left":"왼쪽 화살표", "space":"스페이스바", "key":"키 {0}",
                button:"버튼", checkbox:"체크박스", slider:"슬라이더", picker:"선택 목록",
                checked:"선택됨", unchecked:"선택 안 됨", skipIntro:"인트로 건너뛰기",
                locked:"잠김", unlocked:"잠금 해제됨", position:"총 {total}개 중 {current}번째"
            },
            JAPANESE: {
                "movement":"移動", "pages":"ページ", "openPage":"「{0}」ページを開く",
                "overworld.north":"北へ移動", "overworld.south":"南へ移動",
                "overworld.east":"東へ移動", "overworld.west":"西へ移動",
                "overworld.interact":"目の前のものを調べる",
                "Enter":"エンター", "Escape":"エスケープ", "Home":"ホーム", "End":"エンド", "Shift":"シフト", "Ctrl":"コントロール",
                "Alt":"オルト", "Page Up":"ページアップ", "Page Down":"ページダウン", "Delete":"デリート", "Insert":"インサート",
                "Backspace":"バックスペース", "Tab":"タブ", "Caps Lock":"キャプスロック", "Num":"テンキー", "Pause":"ポーズ",
                "Num Lock":"ナムロック", "Scroll Lock":"スクロールロック",
                "dialogues":"会話", "dialogue.advance":"会話を進める", "dialogue.repeat":"直前のセリフを読み上げる",
                "dialogue.line":"{0}：{1}",
                "bindings":"キー設定", "about":"このMODについて", "global":"共通", "menus":"メニューと類似画面", "combat":"戦闘",
                "overworld":"フィールド", "inventory":"所持品", "reset":"すべてのショートカットをリセット", "ui.activate":"実行 / 決定",
                "ui.back":"キャンセル / 戻る", "navigation":"メニュー操作", "ui.down":"次の項目", "ui.up":"前の項目",
                "ui.first":"最初の項目", "ui.last":"最後の項目", "sliders":"スライダー", "ui.right":"増やす", "ui.left":"減らす",
                "ui.fineRight":"少し増やす", "ui.fineLeft":"少し減らす", "homepage":"ホームページを開く", "version":"バージョン：{0}",
                "empty":"使用できる操作はありません", "unbound":"未割り当て", "binding":"{0}：{1}",
                "press":"「{0}」に割り当てるキーまたはキーの組み合わせを押してください", "confirm":"{0}。Enterで決定、Escでキャンセルします。",
                "conflict":"{0}を使うと「{1}」の割り当てが解除されます。Enterで決定、Escでキャンセルします。",
                "restored":"すべてのショートカットをリセットしました。", "saveError":"ショートカットを保存できませんでした。",
                "recovery":"MODメニューでは標準のキー設定を使用します。", "down":"下矢印", "up":"上矢印", "right":"右矢印", "left":"左矢印",
                "space":"スペース", "key":"キー {0}",
                button:"ボタン", checkbox:"チェックボックス", slider:"スライダー", picker:"選択リスト",
                checked:"チェックあり", unchecked:"チェックなし", skipIntro:"オープニングをスキップ",
                locked:"未解除", unlocked:"解除済み", position:"全{total}件中{current}件目"
            }
        };

        private var byId:Object = {};
        private var current:Object;

        private var strings:Object;
        private var pageLabels:Object = {};

        public function Localization(options:Object, gameStrings:Object) {
            strings = gameStrings;
            for each (var action:Object in KeyBindings.actions) {
                if (action.group == "pages") pageLabels[action.id] = action.label;
            }
            for (var name:String in messages) byId[options[name]] = messages[name];
            selectLanguage(options.language);
        }

        public function selectLanguage(id:int):Boolean {
            var next:Object = byId[id] || messages.ENGLISH;
            if (current == next) return false;
            current = next;
            return true;
        }

        public function pageName(id:String):String {
            return strings.getMenusFile()[pageLabels[id]];
        }

        public function backLabel():String {
            return strings.getMenusFile().main9;
        }

        public function text(key:String):String {
            if (pageLabels[key]) return format("openPage", pageName(key));
            return current[key] || messages.ENGLISH[key] || key;
        }

        public function format(key:String, first:String, second:String = ""):String {
            return text(key).replace("{0}", first).replace("{1}", second);
        }

        private static const KEY_NAMES:Object = {
            8:"Backspace", 9:"Tab", 13:"Enter", 19:"Pause", 20:"Caps Lock", 27:"Escape",
            32:"space", 33:"Page Up", 34:"Page Down", 35:"End", 36:"Home",
            37:"left", 38:"up", 39:"right", 40:"down", 45:"Insert", 46:"Delete",
            106:"Num *", 107:"Num +", 109:"Num -", 110:"Num .", 111:"Num /",
            144:"Num Lock", 145:"Scroll Lock", 186:";", 187:"=", 188:",", 189:"-",
            190:".", 191:"/", 192:"`", 219:"[", 220:"\\", 221:"]", 222:"'"
        };

        public function keyName(chord:String):String {
            if (!chord) return text("unbound");
            var parts:Array = chord.split("+");
            var code:int = int(parts.pop());
            var name:String;
            for (var i:int = 0; i < parts.length; i++) parts[i] = text(parts[i]);
            if (code >= 106 && code <= 111 && KEY_NAMES[code]) name = text("Num") + KEY_NAMES[code].substr(3);
            else if (KEY_NAMES[code]) name = text(KEY_NAMES[code]);
            else if ((code >= 48 && code <= 57) || (code >= 65 && code <= 90)) name = String.fromCharCode(code);
            else if (code >= 112 && code <= 135) name = "F" + (code - 111);
            else if (code >= 96 && code <= 105) name = text("Num") + " " + (code - 96);
            else name = format("key", String(code));
            parts.push(name);
            return parts.join(" + ");
        }

        public function position(index:int, total:int):String {
            return text("position").replace("{current}", String(index + 1)).replace("{total}", String(total));
        }
    }
}
