package {
    // Keys match Options constants. The order of the language buttons differs
    // from the numeric IDs, especially for the East Asian languages.
    public class Localization {
        private static const messages:Object = {
            ENGLISH: {
                button:"button", checkbox:"checkbox", slider:"slider", picker:"picker",
                checked:"Checked", unchecked:"Unchecked", skipIntro:"Skip intro",
                locked:"locked", unlocked:"unlocked", position:"{current} of {total}"
            },
            SPANISH: {
                button:"botón", checkbox:"casilla de verificación", slider:"control deslizante", picker:"selector",
                checked:"Marcada", unchecked:"Desmarcada", skipIntro:"Saltar introducción",
                locked:"bloqueada", unlocked:"desbloqueada", position:"{current} de {total}"
            },
            PORTUGUESE: {
                button:"botão", checkbox:"caixa de seleção", slider:"controle deslizante", picker:"seletor",
                checked:"Marcada", unchecked:"Desmarcada", skipIntro:"Pular introdução",
                locked:"bloqueada", unlocked:"desbloqueada", position:"{current} de {total}"
            },
            FRENCH: {
                button:"bouton", checkbox:"case à cocher", slider:"curseur", picker:"sélecteur",
                checked:"Cochée", unchecked:"Décochée", skipIntro:"Passer l’introduction",
                locked:"verrouillée", unlocked:"déverrouillée", position:"{current} sur {total}"
            },
            GERMAN: {
                button:"Schaltfläche", checkbox:"Kontrollkästchen", slider:"Schieberegler", picker:"Auswahlliste",
                checked:"Aktiviert", unchecked:"Deaktiviert", skipIntro:"Intro überspringen",
                locked:"gesperrt", unlocked:"freigeschaltet", position:"{current} von {total}"
            },
            POLISH: {
                button:"przycisk", checkbox:"pole wyboru", slider:"suwak", picker:"lista wyboru",
                checked:"Zaznaczone", unchecked:"Niezaznaczone", skipIntro:"Pomiń intro",
                locked:"zablokowany", unlocked:"odblokowany", position:"{current} z {total}"
            },
            RUSSIAN: {
                button:"кнопка", checkbox:"флажок", slider:"ползунок", picker:"список выбора",
                checked:"Установлен", unchecked:"Снят", skipIntro:"Пропустить вступление",
                locked:"заблокирована", unlocked:"разблокирована", position:"{current} из {total}"
            },
            CHIN_SIMP: {
                button:"按钮", checkbox:"复选框", slider:"滑块", picker:"选择器",
                checked:"已选中", unchecked:"未选中", skipIntro:"跳过开场动画",
                locked:"未解锁", unlocked:"已解锁", position:"第{current}项，共{total}项"
            },
            CHIN_TRAD: {
                button:"按鈕", checkbox:"核取方塊", slider:"滑桿", picker:"選擇器",
                checked:"已勾選", unchecked:"未勾選", skipIntro:"跳過開場動畫",
                locked:"未解鎖", unlocked:"已解鎖", position:"第{current}項，共{total}項"
            },
            VIETNAMESE: {
                button:"nút", checkbox:"hộp kiểm", slider:"thanh trượt", picker:"danh sách lựa chọn",
                checked:"Đã chọn", unchecked:"Chưa chọn", skipIntro:"Bỏ qua đoạn mở đầu",
                locked:"chưa mở khóa", unlocked:"đã mở khóa", position:"{current} trên {total}"
            },
            KOREAN: {
                button:"버튼", checkbox:"체크박스", slider:"슬라이더", picker:"선택 목록",
                checked:"선택됨", unchecked:"선택 안 됨", skipIntro:"인트로 건너뛰기",
                locked:"잠김", unlocked:"잠금 해제됨", position:"총 {total}개 중 {current}번째"
            },
            JAPANESE: {
                button:"ボタン", checkbox:"チェックボックス", slider:"スライダー", picker:"選択リスト",
                checked:"チェックあり", unchecked:"チェックなし", skipIntro:"オープニングをスキップ",
                locked:"未解除", unlocked:"解除済み", position:"全{total}件中{current}件目"
            }
        };

        private var byId:Object = {};
        private var current:Object;

        public function Localization(options:Object) {
            for (var name:String in messages) byId[options[name]] = messages[name];
            selectLanguage(options.language);
        }

        public function selectLanguage(id:int):Boolean {
            var next:Object = byId[id] || messages.ENGLISH;
            if (current == next) return false;
            current = next;
            return true;
        }

        public function text(key:String):String {
            return current[key] || messages.ENGLISH[key] || key;
        }

        public function position(index:int, total:int):String {
            return text("position").replace("{current}", String(index + 1)).replace("{total}", String(total));
        }
    }
}
