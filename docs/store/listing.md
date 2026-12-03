# Google Play store listing – Marbelt

Everything needed for the Play Console "Main store listing" and "App content" pages.

## Files in this folder
| File | Play Console field | Size |
|---|---|---|
| `../../assets/icon/icon_512.png` | App icon | 512×512 PNG |
| `feature_graphic.png` | Feature graphic | 1024×500 PNG |
| `screenshots/*.png` | Phone screenshots (2–8) | 1080×1920 PNG |

Regenerate the art after visual changes:
```bash
godot --path . --resolution 1024x500 -s tools/make_store_art.gd    # feature graphic
godot --path . --resolution 540x960 -s tools/make_store_shots.gd   # phone screenshots
```

## Basic details
- **App name:** Marbelt
- **Category:** Game → Puzzle
- **Tags:** Puzzle, Casual, Offline, Relaxing
- **Contains ads:** No
- **In-app purchases:** No (coins are earned by playing only)
- **Privacy policy URL:** https://github.com/abdelrhmn-ismail/Marbelt-Game/blob/main/PRIVACY.md

## English

**Short description** (80 characters max):
> Tap the crates, send the marbles around the belt and fill every tray by color!

**Full description:**
> Marbelt is a relaxing color-sorting puzzle with a twist: everything rides a conveyor belt.
>
> Tap a crate to drop its marbles onto the belt. As the belt loops around, each marble drops into a tray of
> its own color. Fill a tray with 3 matching marbles to clear it and bring in the next one. But the belt has
> limited room: open crates in the wrong order and it jams!
>
> FEATURES
> • 500 levels, from a gentle start to real brain-teasers
> • Every level is checked to be solvable
> • Locked, mystery, frozen and chained crates keep things fresh
> • A new Daily Challenge every day: keep your streak going for bigger rewards
> • Earn up to 3 stars per level by keeping the belt under its limit
> • Color symbols on every marble, so similar colors are easy to tell apart
> • Earn coins and use boosters: +5 Slots, Magnet and Reveal
> • 8 areas with their own colors, a new one every 25 levels
> • Calm original music, satisfying sounds and haptics
> • Works offline, no ads, no tracking
>
> Plan ahead, keep the belt moving, and sort them all!

## العربية

**وصف قصير** (80 حرف بحد أقصى):
> افتح الصناديق، ودّي البلي على السير، واملأ كل صينية بلونها!

**الوصف الكامل:**
> Marbelt لعبة ألغاز هادية لفرز الألوان، بس كل حاجة فيها ماشية على سير دوّار.
>
> دوس على صندوق عشان البلي اللي فيه ينزل على السير. ومع دوران السير، كل بلية بتقع في الصينية اللي بلونها.
> املأ الصينية بـ 3 بليات من نفس اللون عشان تخلص وتيجي اللي بعدها. بس خلي بالك: السير مساحته محدودة،
> ولو فتحت الصناديق بترتيب غلط هيقف!
>
> المميزات
> • 500 مرحلة، من البداية السهلة لحد الألغاز الصعبة
> • كل مرحلة متأكدين إن ليها حل
> • صناديق مقفولة، ومفاجأة، ومتلجة، ومربوطة بسلسلة
> • تحدي يومي جديد كل يوم: حافظ على السلسلة عشان مكافأة أكبر
> • اكسب لحد 3 نجوم في كل مرحلة لو حافظت على السير تحت الحد
> • علامة على كل لون عشان الألوان القريبة من بعض تبقى سهلة
> • اجمع عملات واستخدم المساعدات: +5 أماكن، والمغناطيس، والكشف
> • 8 مناطق بألوان مختلفة، منطقة جديدة كل 25 مرحلة
> • موسيقى هادية من تأليفنا، وأصوات واهتزاز ممتعين
> • بتشتغل من غير إنترنت، من غير إعلانات، ومن غير تتبع

## App content answers
- **Privacy policy:** URL above.
- **Ads:** No, the app does not contain ads.
- **App access:** All functionality is available without special access.
- **Content rating (IARC questionnaire):** Category "Game"; answer **No** to violence, fear, sexuality,
  language, controlled substances, gambling, user interaction, sharing location and digital purchases.
  Expected rating: Everyone / PEGI 3.
- **Target audience:** Choose the age groups you want. If you include children under 13, the app already meets
  the Families policy basics (no ads, no data collection), but Google will review it more strictly.
- **Data safety:** "Does your app collect or share any of the required user data types?" → **No**.
  Data is not encrypted in transit because nothing is sent. Users can't request deletion because nothing is collected.
- **Government app / Financial features / Health:** No.
