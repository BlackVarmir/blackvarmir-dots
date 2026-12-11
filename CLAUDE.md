# CLAUDE.md

Інструкція для Claude Code в репозиторії **BlackVarmir/blackvarmir-dots**. Спілкуйся з власником українською. Тут описано лише те, що є в репозиторії; щоб дізнатися більше, читай `README.md`, `installer/README.md`, `iso/README.md` і коментарі в коді.

## Що це

BlackVarmir Arch: дистрибутив на базі Arch Linux у стилі «Varmir Dark Glass». Репозиторій містить конфіги робочого середовища (dotfiles), оболонку, системні скрипти, графічний установник і збірку ISO. Автор: Oleksandr (GitHub `BlackVarmir`), проєкт частина екосистеми Varmir.

Стек:
- **Hyprland 0.55+** з конфігом у форматі **Lua** (`home/.config/hypr/`)
- **Quickshell (QML)**: панель, Spotlight, огляд столів із доком, центр керування, сповіщення, налаштування, блокування, Alt+Tab, установник
- **Bash** для `install.sh` і `system/bin/*`, **Python** для бекенда установника і перевірки перекладів
- hyprlock/hypridle, kitty, fish, starship, SDDM, GRUB, snapper (btrfs), archiso

## Структура

```
install.sh                  встановлення (запускати з кореня репозиторію)
packages/pacman.txt         пакети з офіційних репозиторіїв
packages/aur.txt            пакети з AUR
home/.config/               конфіги; ~/.config/<тека> — симлінки сюди
  hypr/hyprland.lua         точка входу Hyprland
  hypr/modules/*.lua        env · monitors · look · animations · input · rules · apps · binds · autostart · vm
  quickshell/*.qml          уся оболонка (shell.qml — точка входу)
  quickshell/Theme.qml      кольори, шрифти, радіуси, тривалості, закріплені застосунки дока
  quickshell/Strings.qml    словники uk і en; Tr.qml — функція перекладу
  quickshell/Settings.qml   збережені налаштування (~/.config/blackvarmir/settings.json)
  kitty/ fish/ gtk-3.0/ gtk-4.0/ qt6ct/ xdg-desktop-portal/ starship.toml
system/bin/                 blackvarmir-update, -settings-helper, -firstboot, -bootcheck, -snapshot-info та ін.
system/{etc,grub,pacman,sddm,systemd}/   системні файли, тема GRUB, хуки pacman, тема SDDM, служби
installer/                  backend.py (диски, план, виконання), chroot-setup.sh, tests/
iso/                        build.sh, profile/ (archiso), aur.txt
scripts/check-strings.py    перевірка перекладів
docs/PERFORMANCE.md         чеклист продуктивності
assets/wallpapers/          шпалери
```

## Встановлення і запуск

```bash
sudo pacman -S --needed git
git clone https://github.com/BlackVarmir/blackvarmir-dots.git ~/blackvarmir-dots
cd ~/blackvarmir-dots && ./install.sh      # прапорці: --cachyos, --skip-gpu
```

Скрипт можна запускати повторно: старі конфіги йдуть у `~/.config/blackvarmir-backup-<дата>`, нові підключаються симлінками на репозиторій. `BV_CHROOT=1` означає запуск установником усередині `arch-chroot`.

Quickshell сам перезавантажує QML при зміні файлів, окремий перезапуск не потрібен. Зміни Hyprland підхоплює `hyprctl reload`. Якщо гаряче перезавантаження не вдалося (буває після `git switch`/`pull` з новими .qml-файлами), `hypr/scripts/bv-qs-watch` перезапускає оболонку повністю (журнал: `journalctl --user -t bv-qs-watch`).

## Автооновлення і DotsUpdate

- `system/bin/blackvarmir-update`: `check` (git fetch, друкує стан у JSON), `apply [--auto|--force]`, `rollback`. Перед застосуванням робить знімок snapper (якщо налаштований), після `git reset --hard origin/main` перезавантажує Hyprland. `--force` зберігає власні правки в патч у `~/.cache/blackvarmir`.
- Зміни, що торкаються `install.sh`, `packages/`, `system/` або нових тек у `home/.config`, автоматично не застосовуються: стан повертає `needsInstall`, і користувач запускає `install.sh` сам.
- `home/.config/quickshell/DotsUpdate.qml` — **Singleton**, що викликає цей скрипт. Перевірка через 2 хв після старту і раз на 3 години; автооновлення діє лише на гілці `main` без власних змін і без потреби в root. Керується `Settings.data.autoUpdate`.
- Важливо: Quickshell створює singleton лише при першому посиланні на нього. Тому `shell.qml` викликає `DotsUpdate.check()` при запуску. Якщо додаєш новий singleton з таймерами або фоновою роботою, згадай його в `shell.qml`.
- Оновлення пакетів (окремо від dots) — `Updates.qml`: `checkupdates` і `paru -Qua` раз на 3 години.
- Репозиторій на встановленій системі лежить у `~/blackvarmir-dots`.

## Установник і ISO

- Інтерфейс — `home/.config/quickshell/Installer.qml`, бекенд — `installer/backend.py` (`disks`, `plan`, `run`). Нічого не пише на диск без `"confirm": true`. `BV_DRYRUN=1` лише показує план. `BV_NOUPDATE=1` вимикає самооновлення установника.
- Тести: `python3 -m unittest discover -s installer/tests`.
- Установник після кроку мережі сам тягне `main` з GitHub у `~/.cache/blackvarmir-installer/repo`, синхронізує `installer/` і `quickshell` і продовжує з того ж кроку.
- ISO: `iso/build.sh` (потрібен Arch, root для `mkarchiso`, `sudo pacman -S archiso`). Деталі в `iso/README.md`.
- **Диски:** перевіряй будь-яку логіку розмітки лише на порожніх або віртуальних дисках, ніколи на реальному диску з Windows чи даними.

## Домовленості по коду

- Коментарі в коді, повідомлення для користувача і документація — українською.
- Кольори, шрифти, радіуси, тривалості беруться з `Theme.qml`, не хардкодь їх у компонентах.
- Налаштування користувача живуть окремо від репозиторію (`~/.config/blackvarmir/`), щоб `git pull` їх не перезаписував.
- Дії, що потребують root, ідуть через `pkexec` і `blackvarmir-settings-helper`, який приймає лише перелічені дії.
- Уважно з фіксованими розмірами контейнерів у QML: тексти різною мовою мають різну довжину (перевіряй обрізання і накладання).
- У QML `lastIpcObject` вікон Hyprland сам не оновлюється: перед читанням викликай `Hyprland.refreshToplevels()`.

## Переклади (i18n)

Переклади лежать не в JSON, а в `home/.config/quickshell/Strings.qml` (словники `uk` і `en`), використання `Tr.t("ключ")` або `Tr.t("ключ", арг0, арг1)` з підстановкою `{0}`, `{1}`. Мови перелічено в `Tr.languages`. Новий рядок додавай в обидва словники. Після змін запускай з кореня:

```bash
python3 scripts/check-strings.py
```

Ключі, що збираються динамічно (`"set." + id`), треба додавати в `DYNAMIC` у скрипті.

## Перевірка змін

- `python3 scripts/check-strings.py` — переклади.
- `pyside6-qmllint home/.config/quickshell/<файл>.qml` — синтаксис QML. Він не знає специфіки Quickshell, тож не вважай відсутність помилок доказом. Хибні попередження про `Theme.*` та інші singleton ігноруй.
- `python3 -m unittest discover -s installer/tests` — бекенд установника.
- Інтерфейс Quickshell у цьому середовищі запустити не можна: перевіряє власник на своєму залізі, тож чесно пиши в PR, що саме не перевірено в живому Quickshell.

## Git і PR

- Одна зміна — одна гілка від актуального `main` (`fix/…`, `feat/…`, `docs/…`).
- Коміт від імені `BlackVarmir <blackvarmir@gmail.com>`. **Без рядків атрибуції Claude** (`Co-Authored-By`, `Claude-Session`) у комітах і описах PR.
- PR відкривай через `gh api repos/BlackVarmir/blackvarmir-dots/pulls`; мердж робить власник кнопкою «Squash and merge». Заголовок і опис українською, коротко: що було не так і що змінено.
- Ніколи не роби force-push. Конфлікти розв'язуй злиттям `origin/main` у свою гілку.
- Якщо щось не перевірено на залізі, пиши про це в описі PR.
- Не коміть паролі, ключі та скріншоти з паролями.

## Поточний стан і відомі обмеження

Зроблено (див. `README.md`, розділ «Далі»): оболонка, огляд столів, центр керування, Wi-Fi/Bluetooth/VPN, налаштування, переклад uk/en, знімки й запис, буфер обміну, календар і погода, знімки системи (snapper, GRUB), оновлення з GitHub, установник, збірка ISO.

Відомо з розробки:
- Режими установника «вільне місце» (`plan_free`) і «поруч із Windows» перевірені лише на синтетичних дисках у тестах, не на реальному чи віртуальному диску.
- Самооновлення установника і відновлення кроку після перезавантаження оболонки залежать від hot-reload Quickshell, тестувались лише вручну.
- Зміни установника потрапляють на живий ISO лише після нової збірки образу; до того самооновлення тягне їх із GitHub за наявності інтернету.
- Bluetooth: агент спарювання `bt-agent` (пакет `bluez-tools`) стартує з `autostart.lua`; без нього BlueZ відхиляє pairing. `BtAudio.qml` перемикає вихід на Bluetooth-навушники при підключенні, і це ще не підтверджено на залізі.
- GRUB може показувати зайві пункти os-prober для EFI-завантажувачів.
- Усе, що стосується інтерфейсу, власник перевіряє на Dell Precision 7530 (Intel + Nvidia) і у VMware.
