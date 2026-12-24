# PallyPowerBars

A Titan Panel (LibDataBroker) plugin for [PallyPower](https://www.curseforge.com/wow/addons/pallypower) on World of Warcraft: Forever.

- **Text**: `PP (2/3)`. The first number is the fewest different blessings anyone in your group has (you too, a normal and a Greater one of a kind count once). The second is how many paladins are in the group, so how many each player could have. The text turns green once everyone has a blessing from you. Players who are out of sight, dead or offline are left out.
- **Left-click**: buffs the next player who needs a blessing, the same as PallyPower's **Auto Greater Blessing Key** (normal blessings while you don't know a Greater one yet). Out of combat only.
- **Shift-left-click**: blesses your target. The **Bless mouseover or target** key (Options → Keybindings → PallyPowerBars) blesses the friendly player under your mouse, in the world or on a unit frame, or else your target. Both use the normal blessing PallyPower has assigned to their class, at the rank that fits their level. This works for any friendly player, also one outside your group, whom PallyPower itself can't see.
  - If they already have that blessing from another paladin, they get the next useful one for their class: Kings, then Might or Wisdom.
  - **In combat** the key still works, but always casts Kings (Might or Wisdom if you don't know Kings), because the game doesn't let addons pick a spell during combat. It replaces your own blessing on that player. Shift-left-click doesn't work in combat.
- **Right-click**: a menu to hide or show PallyPower's bars, and to open its blessing assignments or options.
- `/ppbars` hides or shows the bars too.

Hidden bars stay hidden after a reload, and PallyPower's Auto Buff keys keep working. The bars can't change during combat, so that waits until combat ends.

While the mouse is on the plugin, a button of this addon lies over it so that a click can cast. So you can't drag this plugin around Titan Panel, and its right-click shows this menu, not Titan's own.

## Installation

- **With [WowUp](https://wowup.io):** choose **Get Addons**, then **Install from URL**, and paste `https://github.com/tigertom00/PallyPowerBars`. WowUp then keeps it up to date.
- **By hand:** download the zip of the [latest release](https://github.com/tigertom00/PallyPowerBars/releases/latest) and unpack it in `World of Warcraft/_forever_/Interface/AddOns/`.

Install [PallyPower](https://www.curseforge.com/wow/addons/pallypower) as well.

Restart the game if it's running, as it only finds new addons when it starts. Then add it in Titan: right-click the bar → **Plugins** → **PallyPowerBars**.

MIT License.
