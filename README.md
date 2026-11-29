<p align="center"><img src=".github/assets/catatonia_logo.gif" width="520" alt="CATATONIA"></p>

# Z-City: CATATONIA

**Open Beta · Garry’s Mod**

[English](#english) · [Русский](#русский) · [Showcase](#showcase)

## English

A hardcore horror fork of Z-City for Garry’s Mod, inspired by *Afraid of Monsters*. CATATONIA brings together the full **AoM Coop** campaign mode, a monochrome interface redesign and reworked survival, equipment and loot mechanics.

### Afraid of Monsters / WON interface

- **Garry’s Mod main menu and pause menu.** A monochrome logo and gamemode icon, the `AoM.ttf` typeface, translucent panels and thin glowing white WON frames. The pause menu includes a full-body 3D preview of your current character with Appearance customization, clothing, accessories and armor.
- **HUD, weapon selector and Q menu.** Monochrome health and ammo indicators and a top-center inventory selector with silhouettes, item counts and the `AoM_HUD.ttf` typeface. The monochrome action wheel opens with **Q**. Voice cards show the speaker’s avatar and volume.
- **Tab scoreboard.** Player and spectator lists, ping, Join / Spectate, mute and voice volume. The admin context menu includes Reset Organism and karma controls when karma is enabled.
- **VGUI panels.** Attachments, settings, Appearance, achievements, account and voting panels share the same style. Achievement descriptions wrap and the card scrolls when it runs out of room.
- **Discord and Steam Rich Presence.** Discord displays the active mode and full map name, for example **AoM Coop — aom_hospital**. Steam Presence uses the **Z-City: CATATONIA** name. Both integrations require their respective client modules. [gdiscord](https://github.com/fluffy-servers/gmod-discord-rpc/releases/tag/1.2.1) · [steamrichpresencer](https://github.com/YuRaNnNzZZ/gmcl_steamrichpresencer/releases/tag/2023.07.20)
  <p align="center"><img src=".github/assets/catatonia_discord_rpc.png" width="520" alt="discord rpc showcase"></p>

### AoM Coop

- **Director’s Cut campaign.** **AoM CO-OP Content | CATATONIA** includes **54 maps and four endings**. Maps prefixed `aom_` or `aomdc_` select the mode automatically. A full run begins on `aom_hospital`. The campaign supports solo and co-op play.
- **Appearance and chapter transitions.** Appearance is applied at spawn and equipment carries over between chapters. `trigger_changelevel` waits for all living teammates. A notice in the center of the screen shows when the team is gathering or the map is changing.
- **VJ Base monsters.** Movement and animations are slower, attack sequences have pauses, and melee damage is capped. Monsters can detect nearby players in direct line of sight, including ragdolled players. Combat injuries still use the `organism` system. Random background symptoms are disabled in AoM Coop.
- **Campaign loot.** The port’s weapons and ammo are replaced with Z-City gear. Batteries and some medical pickups become bandages, painkillers or medkits. Regular supplies scale with team size. The hospital flashlight and Addiction’s spear remain single story pickups.
- **Flashlights.** The handheld flashlight casts a brighter, wider beam in AoM Coop. **AoM Flashlight** gives two-handed firearms, including the Remington 870, the same beam. It mounts through the attachment menu without a dedicated rail or an added 3D model and uses the normal flashlight key. One is guaranteed at the Remington cache on `aom_city2`, with rare drops on later maps.
- **Full-run achievements.** **Facing the Nightmare** unlocks on the first eligible ending. **Shattered Mind** advances by 25% for every unique Director’s Cut ending. The starting roster is recorded by SteamID64 on `aom_hospital`. Eligible runs use the normal chapter exits and keep `sv_cheats` disabled throughout. Direct finale loads and late joins are ineligible.

### Survival and add-on weapons

- **Melee Sling.** A separate sling keeps compatible heavy two-handed melee weapons at your hip when you switch slots. It can be worn alongside the regular Weapon Sling.
- **Searching.** Switch to empty hands before opening another character’s inventory, including a corpse or ragdoll.
- **Karma.** The server variable `catatonia_karma` defaults to `0`, disabling karma penalties and low-karma effects. Set it to `1` to restore standard Z-City karma behavior.
- **Optional add-ons.** AoM / Cry of Fear melee weapons and the standalone one-handed **Malorian Arms 3516** are supported as loot. The Malorian is a rare Homicide drop when its add-on is installed. **AoM SFX** is a separate add-on with a sound-settings toggle and replaces sounds for some surfaces.

---

<p align="center"><img src=".github/assets/catatonia_logo.gif" width="520" alt="CATATONIA"></p>

## Русский

Хардкорный хоррор-форк Z-City в эстетике *Afraid of Monsters*. В CATATONIA есть полноценный сюжетный режим **AoM Coop**, монохромный редизайн интерфейса и переработанные механики выживания, экипировки и лута.

## Возможности

### Интерфейс в стиле Afraid of Monsters / WON

- **Главное меню Garry’s Mod и пауз-меню.** Чёрно-белый логотип и иконка режима, шрифт `AoM.ttf`, полупрозрачные панели и тонкие белые WON-рамки со свечением. В пауз-меню есть 3D-превью персонажа в полный рост с внешностью из Appearance, одеждой, аксессуарами и бронёй.
- **HUD, селектор оружия и Q.** Монохромные индикаторы здоровья и патронов, верхний селектор с силуэтами, счётчиками предметов и шрифтом `AoM_HUD.ttf`. Чёрно-белое радиальное меню действий открывается на **Q**. Голосовые плашки показывают аватар и громкость говорящего.
- **Scoreboard на Tab.** Списки игроков и зрителей, пинг, Join / Spectate, мут и регулировка громкости. Администратору доступны контекстные действия, включая Reset Organism и управление включённой кармой.
- **Окна VGUI.** Общий стиль для меню обвесов, настроек, внешности, достижений, аккаунта и голосований. Карточки достижений переносят длинный текст и прокручиваются при нехватке места.
- **Discord и Steam Rich Presence.** Discord показывает активный режим и полное имя карты, например **AoM Coop — aom_hospital**. Steam Presence использует название **Z-City: CATATONIA**. Для интеграций нужны отдельные клиентские модули. [gdiscord](https://github.com/fluffy-servers/gmod-discord-rpc/releases/tag/1.2.1) · [steamrichpresencer](https://github.com/YuRaNnNzZZ/gmcl_steamrichpresencer/releases/tag/2023.07.20)
  <p align="center"><img src=".github/assets/catatonia_discord_rpc.png" width="520" alt="discord rpc showcase"></p>

### AoM Coop

- **Кампания Director’s Cut.** В контент-паке **AoM CO-OP Content | CATATONIA** — **54 карты и четыре концовки**. Режим автоматически выбирается на картах `aom_` и `aomdc_`. Полный забег начинается на `aom_hospital`. Можно играть соло и с друзьями.
- **Внешность и переходы.** При спавне применяется Appearance, а экипировка переносится между главами. `trigger_changelevel` ждёт живых участников команды. Плашка в центре экрана показывает ожидание или смену карты.
- **Монстры VJ Base.** Движение и анимации замедлены, между сериями атак есть пауза, урон ближнего боя ограничен. Монстры замечают игроков вблизи при прямой видимости, включая лежащих в рэгдолле. Боевые травмы остаются в системе `organism`, а фоновые случайные симптомы отключены для AoM Coop.
- **Лут кампании.** Оружие и патроны порта подменяются экипировкой Z-City. Батарейки и часть медицинских предметов превращаются в бинты, обезболивающие и аптечки. Обычный лут масштабируется по размеру команды. Сюжетный фонарик и копьё босса Addiction остаются единичными.
- **Фонарики.** Ручной фонарик в AoM Coop даёт усиленный широкий луч. **AoM Flashlight** переносит тот же профиль на двуручные стволы, включая Remington 870. Его можно поставить через меню обвесов без штатной планки. Он не добавляет 3D-модель на оружие и включается обычной клавишей фонарика. Гарантированная копия лежит на развилке на `aom_city2`, на поздних картах обвес встречается редко.
- **Достижения за полный забег.** **Facing the Nightmare** открывается за первую зачтённую концовку. **Shattered Mind** даёт по 25% за каждую уникальную концовку Director’s Cut. Состав фиксируется по SteamID64 на старте `aom_hospital`. Для зачёта нужны штатные переходы и выключенный `sv_cheats` на протяжении забега. Прямая загрузка финала и позднее подключение исключают зачёт.

### Выживание и дополнительное оружие

- **Melee Sling.** Отдельный ремень удерживает совместимое тяжёлое двуручное оружие ближнего боя на бедре при смене слота. Его можно носить вместе с обычным Weapon Sling.
- **Обыск.** Чтобы открыть чужой инвентарь, в том числе обыскать тело или рэгдолл, переключитесь на пустые руки.
- **Карма.** Серверная переменная `catatonia_karma` по умолчанию равна `0`. При этом штрафы и эффекты низкой кармы отключены. Значение `1` возвращает стандартное поведение кармы Z-City.
- **Опциональные аддоны.** Холодное оружие AoM / Cry of Fear и одноручный **Malorian Arms 3516** из отдельного аддона поддерживаются в луте. Malorian редко встречается в Homicide, если оружие установлено. **AoM SFX** подключается отдельно и включается в настройках звука. Он заменяет звуки части поверхностей.

---

## Showcase

![Пауз-меню CATATONIA / CATATONIA pause menu](.github/assets/beta_menu_showcase.gif)

![Селектор оружия / Weapon selector](.github/assets/weapon_selector_preview.gif)

![Радиальное меню на Q / Q action wheel](.github/assets/radial_menu_preview.gif)

![Голосовой чат / Voice chat](.github/assets/voice_chat_preview.gif)

## Авторы и лицензия / Credits and license

Оригинальный режим создала команда **Z-City Johns**. Original gamemode by **Z-City Johns**. [Z-City upstream](https://github.com/uzelezz123/Z-City)

Код форка распространяется по **GNU Affero General Public License v3.0**. The fork’s code is licensed under the same terms. [LICENSE](LICENSE)

