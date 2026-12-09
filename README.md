# Idle Acres

A cozy idle farming game with isometric art, made in **Godot 4.3** for iPhone and iPad.

You start with a 3x3 patch of soil and a handful of coins. Plant wheat, water it, harvest it, and grow into a 10x10 farm that waters, harvests and replants itself while you're away.

All art is drawn in code, and every sound and the music were synthesized by a script in this repo (`tools/make_audio.py`), so there are no third-party assets or licenses to worry about.

## How to play

| Action | How |
| --- | --- |
| Plant | Tap empty soil to plant the selected seed |
| Water | Tap a dry crop (shown by a blue droplet). Dry crops grow at 25% speed |
| Harvest | Tap a ripe crop (shown by sparkles) |
| Pick a seed | Tap a card in the seed bar. The next locked crop shows its unlock price |
| Fill Empty / Swap All | Plant the selected seed on every empty plot, or replant the whole farm with it |
| Move the camera | Drag to pan, pinch (or use the mouse wheel) to zoom |
| Expand | Open **Farm**, or tap the glowing outline at the edge of your farm |

The bottom bar has five tabs: **Crops** (Mastery and unlocks), **Farm** (land and upgrades), **Goals**, **Rebirth** (with the Seed Vault) and **Shop**. A red dot on a tab means there's something you can buy or claim there.

### Progression

The game is built in layers, so there's always a next thing to buy, and the farm keeps working whether you're watching or not.

1. **Tap to farm.** Plant, water and harvest by hand. Unlock 8 crops (Wheat, Carrot, Corn, Tomato, Pumpkin, Strawberry, Sunflower, Golden Wheat). Each one takes longer to grow and earns more per second.
2. **Automate.** The Sprinkler System (auto-water), Harvest Bot (auto-harvest) and Auto-Replanter (auto-replant) take tapping out of the loop. Each one also shows up on the island.
3. **Grow it.** Expand from 3x3 up to 10x10. Upgrades with no level cap: Fertilizer (+20% speed per level) and Market Stall (+25% price per level). Upgrades with a cap: Lucky Clover (double-harvest chance) and Storage Silo (longer offline earnings).
4. **Crop Mastery** (Crops tab). This is the endless coin sink. Every crop has its own level:
   - Each level adds +25% to that crop's value.
   - Levels 10, 25, 50, 100, 150 and so on each **double** it.
   - Each level costs 15% more than the last. Buy x1, x10 or Max.
5. **Rebirth** (Rebirth tab). Sell the farm for **Golden Seeds**:
   - The number of seeds depends on your *lifetime* earnings: the cube root of (lifetime coins / 1M). So 1M gives 1 seed, 8M gives 2, and 1B gives 10.
   - Each seed you own adds +10% income forever.
   - A rebirth resets coins, land, crops, upgrades and Mastery. A good time to rebirth is when it would roughly double your seeds.
6. **Seed Vault** (permanent perks, bought with seeds). Spending seeds does not take away their income bonus.

   | Perk | What it does |
   | --- | --- |
   | Head Start | Start every run with Sprinkler and Harvest Bot |
   | Seed Drill | Start every run with the Auto-Replanter |
   | Green Thumb | +25% growth speed per level (no level cap) |
   | Surveyor | Start with a bigger farm |
   | Long Nap | +4h offline earnings per level (3 levels, up to 24h) |
   | Nest Egg | Start with 10x more coins per level |
   | Seed Catalog | Keep your unlocked crops |
   | Farm Manager | Buys Crop Mastery for you, so the farm levels itself |

7. **Goals** (38 of them): harvests, automation, land, crops, Mastery, lifetime coins, lucky harvests, rebirths, seeds, login streaks and festival prizes. Claiming one gives gems plus a permanent income bonus that lasts through rebirths.
8. **Daily rewards**: a 7-day login streak. A popup shows at launch, and the reward is also in the Goals tab.
   - Days 1, 3 and 6 pay coins: 10, 30 and 60 minutes of your current income.
   - Days 2 and 5 pay gems.
   - Day 4 is a 2x boost, and day 7 is 40 gems plus a 1-hour boost.
   - Missing a day restarts the streak at day 1.
9. **Harvest Festivals**: every 4 hours (on the clock), a 1-hour festival features one of your unlocked crops.
   - That crop sells for **x2**.
   - Harvesting it fills three prize tiers: gems, then coins, then a boost.
   - A pink chip under the coin bar shows the time left and your progress. The Goals tab has a "Plant it everywhere" button.
   - Harvests made while the app is closed count too.

Also:

- **Offline earnings**: an automated farm keeps earning while the app is closed. The limit starts at 4 hours. The Storage Silo raises it to 12 hours (4 levels, affordable during the first run), and the Long Nap perk raises it to 24 hours. You see a "Welcome back" popup when you return.
- **Gems** (premium currency, 20 to start, also earned from goals, daily rewards and festivals): 2x earnings boost, instant harvest, sack of coins.
- **Pacing** (from the balance simulator, playing continuously):
   - Sprinkler at about 7 minutes, Harvest Bot at about 1 hour, Auto-Replanter at about 1.5 hours.
   - The first rebirth is at about 12.5 hours. Later runs take 10 to 14 hours each, and the number of seeds you earn doubles each time.
   - Real players are offline part of that time, and offline earnings stop at the offline limit, so in practice the first rebirth takes about a day or two.

### Sound and music

- **Background music**: a gentle 42-second looping tune (marimba melody, kalimba arpeggios, warm pad, soft bass and shaker) that fades in at launch.
- **Sound effects** for planting, watering, harvesting, lucky double harvests, buying upgrades, unlocking crops, expanding land, rebirth, rewards, menus and errors.
- Harvesting several crops quickly makes each harvest sound a little higher in pitch. Automatic harvests play quietly and are rate-limited, so a big automated farm doesn't get noisy.
- **Music** and **Sound Effects** on/off switches are in **Shop > Settings**. They're saved separately from your farm, so resetting progress keeps them.
- The iOS audio session is set to *Ambient* in `project.godot`, so the game respects the silent switch and the player's own music can keep playing.

### Placeholder monetization

`scripts/monetization.gd` holds stub hooks:

- **Rewarded ads** ("Watch an Ad" for gems, a 2x boost, or tripled offline earnings after 30+ minutes away) show a simulated ad popup and then give the reward.
- **Gem packs** and **Remove Ads** buttons show a "store not connected" message.

To make them real, install an iOS ads plugin (such as an AdMob plugin for Godot 4) and a StoreKit plugin, then replace the bodies of `show_rewarded_ad()` and `purchase()`. The comments in that file explain each step.

## Project layout

```
project.godot          Portrait 720x1280 base resolution, Mobile renderer
export_presets.cfg     iOS (Xcode project) and Web export presets
scenes/main.tscn       Entry scene
scripts/
  game.gd              Autoload "Game": economy, automation, offline, prestige, save/load
  monetization.gd      Autoload "Monetization": placeholder ads and IAP
  audio.gd             Autoload "Audio": sound effects, music, mute settings
  main.gd              Builds the sky, farm and HUD
  farm_view.gd         Isometric renderer, camera, tap, pan and pinch input
  crop_art.gd          Code-drawn crops, used by the farm and the UI
  hud.gd               All UI: currency bar, seed bar, tabs, shop, popups, toasts
  sky.gd               Sky gradient and drifting clouds
assets/icon_1024.png   App icon
assets/audio/sfx/      Sound effects (.wav)
assets/audio/music/    Background music loop (.ogg)
tools/make_audio.py    Synthesizes all the audio (Python + numpy + ffmpeg)
tools/setup_godot.sh   Installs Godot 4.3 + web template (used by Codespaces)
tools/web.sh           Builds the web version and serves it on port 8060
tools/serve_web.py     Small static server for the web build
.devcontainer/         GitHub Codespaces configuration
tests/smoke_test.gd    Headless logic test
tests/screenshot.gd    Renders screenshots of sample game states and each tab
tests/balance_sim.gd   Plays the game automatically to check pacing
```

Progress saves to `user://idle_acres_save.json` every 10 seconds and whenever the app goes to the background.

## Running it

1. Install [Godot 4.3](https://godotengine.org/download) (the standard build, not .NET).
2. In the Project Manager, choose **Import** and select `project.godot`.
3. Press **F5**. The desktop window uses a phone-sized portrait shape, and the mouse works like touch.

Run the logic tests from the project folder:

```bash
godot --headless --path . -s tests/smoke_test.gd
```

## Playing in GitHub Codespaces (in your browser)

The repo includes a dev container that builds a web version of the game and serves it, so you can play without installing anything.

1. On the repo page on GitHub, click **Code > Codespaces > Create codespace on** your branch.
   Or use this link: https://codespaces.new/j2grows-cmd/Idle-Farm
2. Wait for setup. The first start downloads Godot 4.3 and its web export template, which takes a minute or two.
3. A terminal opens and runs `bash tools/web.sh`, which builds the game and starts a server on port **8060**. Your browser should open the game in a new tab. If it doesn't, open the **Ports** tab and click the globe icon next to port 8060.
4. Click once inside the game to enable sound (browsers block audio until you interact with the page).

**After changing code:** press **Ctrl+C** in that terminal, then run `bash tools/web.sh` again and refresh the game tab.

**Phone-sized view:** open your browser's developer tools and turn on device emulation (Chrome: Ctrl+Shift+M or Cmd+Shift+M) to see the game as it looks on an iPhone. On a wide window the UI stays phone-width in the middle.

**Play it on your phone:** in the **Ports** tab, right-click port 8060 and set **Port Visibility** to **Public**, then open the forwarded URL on your phone. Anyone with that link can open it while your Codespace is running.

Other useful commands in the Codespace terminal:

```bash
bash tools/web.sh --build
```

```bash
godot --headless --path . -s tests/smoke_test.gd
```

The web build uses Godot's single-threaded web export, so it doesn't need special server headers. Progress is saved in the browser's storage, separately from the iOS app. The Godot editor itself isn't available in Codespaces because there's no screen; use it on your own computer.

## Building for iOS

You need a Mac with Xcode and an Apple Developer account.

1. In Godot: **Editor > Manage Export Templates > Download and Install**.
2. **Project > Export > iOS**, then fill in:
   - **App Store Team ID**: the 10-character ID from your Apple Developer account
   - **Bundle Identifier**: replace `com.example.idleacres` with your own, such as `com.yourname.idleacres`
3. Click **Export Project**. The preset exports an Xcode project (`export_project_only=true`) into `build/ios/`.
4. Open the `.xcodeproj` in Xcode, choose your signing team, plug in your iPhone and press **Run**.

The game handles the notch and home indicator through the display safe area, and stays in portrait orientation.

## Changing the sounds

To use your own audio, replace any file in `assets/audio/` and keep its name. Godot re-imports it automatically.

To tweak the generated sounds, edit `tools/make_audio.py` (each effect is one small function, and the music's chords and melody are tables near the bottom), then run:

```bash
python3 tools/make_audio.py
```

## Clock-change protection

Players can try to skip ahead by changing the device's clock. The game does three things about it (see the top of `scripts/game.gd`):

1. **It checks the time online.** At launch and whenever the app comes back to the foreground, it reads the time from a web server's `Date` header. That's `TIME_SYNC_URL`; the web build asks the site it was loaded from. If the device clock disagrees, the game uses the server's time. Offline earnings, daily rewards and festivals all follow it, so changing the clock does nothing while the phone is online.
2. **It counts offline time from the furthest time it has seen.** The save keeps the latest time the game has ever seen. Without internet (e.g. airplane mode), moving the clock forward can pay at most one offline cap. Moving it back pays nothing until real time passes that point, so the trick can't be repeated. Each daily reward can only be claimed once per calendar day.
3. **Boosts count down by play time**, not by the clock, so turning the clock back can't stretch them.

Notes:

- The default URL is Apple's homepage, used only for its `Date` header. If you have your own server, use it instead.
- The check is skipped when running from the editor, in tests and in the simulator (set `TIME_SYNC_IN_EDITOR` to try it there). Set `TIME_SYNC_URL` to `""` to turn it off.
- A determined player can still cheat offline, because without a trusted clock the phone is the only source of time. If you add leaderboards or anything competitive, keep the progress on a server and work out offline earnings there.

## Tuning the balance

All the numbers are at the top of `scripts/game.gd`:

- `CROPS`: unlock price, seed cost, grow time (seconds) and sell value
- `UPGRADES`: base cost, cost growth per level, and max level
- `LAND_COSTS`: price of each farm expansion
- `MASTERY_COST_SECS`, `MASTERY_STEP`, `MASTERY_GROWTH`: Mastery prices and power. The first level costs this many seconds of one plot's income.
- `SEED_DIVISOR`, `SEED_BONUS`: lifetime coins per Golden Seed (cube root) and income per seed
- `PERKS`: Seed Vault perks (cost in seeds, cost growth, max level)
- `OFFLINE_AD_MULT`, `OFFLINE_AD_MIN_SECS`: the "welcome back" ad's multiplier (3x) and how long players must be away before it's offered (30 minutes)
- `GOALS`: goal targets, gem rewards and permanent income bonuses
- `DAILY_REWARDS`: the 7-day login cycle (coins are seconds of current income)
- `FESTIVAL_PERIOD`, `FESTIVAL_DURATION`, `FESTIVAL_VALUE`, `FESTIVAL_TIERS`, `FESTIVAL_PRIZES`: festival schedule, price bonus, prize targets (share of the most harvests possible) and prizes

After changing numbers, run the balance simulator. It plays greedily: it taps until the Harvest Bot is bought, then buys whatever is cheapest, rebirths when its seeds would double, and buys perks. It also claims daily rewards and plants each festival's crop. It runs on its own fake clock (`Game.time_override`), so festivals and boosts follow simulated time. It prints a timeline of milestones:

```bash
SIM_RUNS=1 godot --headless --path . -s tests/balance_sim.gd -- 16 1
```

The arguments are simulated hours and taps per second. It takes about 5 seconds per simulated hour. Set `SIM_LIVE=1` to print events as they happen, and `SIM_RUNS=1` to stop after the first rebirth.
