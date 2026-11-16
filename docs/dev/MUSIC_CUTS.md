# The owner's music: where each cut comes from

The game's music is never committed: it lives in the owner's `user://music` folder (see `docs/NHAC_CAN_TAI.md` and
`docs/cinematics/music_to_download.md`). This file records how each installed file was made, so any of them can be
re-made from the owner's original songs.

- Measured on 2026-11-17 with `tools/music/recipe.py`, which matches every installed file against the originals in the
  owner's `Downloads` folder (it only reads both folders).
- A full copy of the installed music, the sfx and the save files, checked file by file, is in
  `.claude/backup/2026-11-17/` in the project folder (git-ignored, and not a temp folder).
- The game plays `<slot>.ogg` before `<slot>.mp3`, so a re-cut must replace both.
- "Gain" compares loudness with the same passage of the original; a limiter was applied after the gain, so a large
  boost reads a little lower here than what was asked for (for example +5 dB reads as about +3 to +4.7).
- Small start offsets (under about 2 s) are the leading silence trimmed at install time, not a creative cut.

## Re-making a cut

```bash
# from SRC, starting at START seconds, LENGTH seconds long (drop -t for "to the end"), GAIN dB, limiter at -2 dBFS
ffmpeg -ss START -t LENGTH -i "SRC" -af "volume=GAINdB,alimiter=limit=0.794,afade=t=in:d=0.03" -q:a 2 slot.mp3
ffmpeg -i slot.mp3 -c:a libvorbis -q:a 6 -ar 48000 slot.ogg
```

The five boss-fight cuts (`seg_d2_boss`, `seg_d3_boss`, `seg_d4_brawl`, `seg_d5_boss`, `seg_d7_phase2`) also fade out over
the last 0.7 s, and their hits are timed to the music: if one is re-cut at another offset, the fight's hit times in its
timeline must be re-aligned (`tools/music/mus.py hits`).

Before overwriting anything in the owner's music folder, copy the old file to `.claude/backup/<date>/` first.

## The table

| Slot | File the game plays | Original song file | Starts at (s) | Length (s) | Original length (s) | Gain (dB, approx.) | Note |
|---|---|---|---|---|---|---|---|
| `ai_intro` | `ai_intro.ogg` | ai_intro_Skeeter Davis - The End Of The World ⧸ HQ 1963.mp3 | 4.90 | 156.2 | 161.1 | +0.0 | cut |
| `ai_reveal` | `ai_reveal.ogg` | ai_reveal_Carl Orff - O Fortuna ~ Carmina Burana.mp3 | 1.40 | 319.8 | 321.2 | -0.0 | cut |
| `boss_d2` | `boss_d2.mp3` | boss_d2_Hungry Like the Wolf.mp3 | 3.14 | 219.2 | 222.3 | -0.0 | cut |
| `boss_d3` | `boss_d3.mp3` | boss_d3_Copacabana.mp3 | 0.44 | 236.3 | 236.8 | +0.0 | cut |
| `boss_d5` | `boss_d5.mp3` | boss_d5_Battle Without Honor or Humanity.mp3 | 1.27 | 148.3 | 149.5 | +0.0 | cut |
| `boss_d7` | `boss_d7.ogg` | boss_d7_AC⧸DC - Thunderstruck.mp3 | 0.80 | 292.2 | 293.0 | -0.1 | cut |
| `cine_d0_brief` | `cine_d0_brief.ogg` | cine_d0_brief_Henry Mancini - “Peter Gunn” (official visualizer).mp3 | 4.45 | 120.8 | 125.3 | +7.8 | cut |
| `cine_d0_exam` | `cine_d0_exam.ogg` | cine_d0_exam_James Brown - I Got You (I Feel Good) (Visualizer).mp3 | 0.10 | 165.5 | 165.6 | +0.0 | whole song |
| `cine_d0_midnight` | `cine_d0_midnight.ogg` | cine_d0_midnight_Mr. Sandman - The Chordettes.mp3 | 1.05 | 142.4 | 143.4 | +0.1 | cut |
| `cine_d0_wake` | `cine_d0_wake.ogg` | cine_d0_wake_Wake Me Up Before You Go-Go.mp3 | 0.15 | 230.5 | 230.7 | -0.0 | whole song |
| `cine_d1` | `cine_d1.ogg` | cine_d1_Booker T. & The MG's - Green Onions (Official Audio).mp3 | 0.25 | 172.8 | 173.0 | -0.0 | whole song |
| `cine_d1_choice` | `cine_d1_choice.ogg` | cine_d1_choice_Mad World.mp3 | 0.26 | 183.4 | 183.7 | +0.0 | whole song |
| `cine_d1_corridor` | `cine_d1_corridor.ogg` | cine_d1_corridor_The Murder Psycho.mp3 | 0.32 | 62.8 | 63.1 | -0.1 | cut |
| `cine_d1_intro` | `cine_d1_intro.ogg` | cine_d1_intro_The X Files Theme.mp3 | 0.05 | 202.0 | 202.1 | +0.0 | whole song |
| `cine_d2` | `cine_d2.ogg` | cine_d2_Born To Be Wild (Single Version).mp3 | 0.30 | 212.6 | 212.9 | -0.0 | whole song |
| `cine_d2_intro` | `cine_d2_intro.mp3` | cine_d2_intro_Who Let the Dogs Out.mp3 | 0.57 | 197.3 | 197.9 | +0.0 | cut |
| `cine_d3` | `cine_d3.ogg` | cine_d3_Lou Bega - Mambo No. 5 (A Little Bit of...).mp3 | 3.00 | 218.3 | 221.3 | -0.0 | cut |
| `cine_d3_intro` | `cine_d3_intro.mp3` | cine_d3_intro_A Real Hero.mp3 | 6.50 | 261.4 | 267.9 | -0.5 | cut |
| `cine_d3_mannequins` | `cine_d3_mannequins.mp3` | cine_d3_mannequins_Toccata and Fugue in D minor.mp3 | 0.69 | 560.0 | 560.7 | -0.0 | cut |
| `cine_d4` | `cine_d4.ogg` | cine_d4_Every Breath You Take.mp3 | 0.30 | 252.4 | 252.7 | +0.0 | whole song |
| `cine_d4_intro` | `cine_d4_intro.ogg` | cine_d4_intro_Stayin Alive.mp3 | 0.56 | 241.4 | 242.0 | +0.0 | cut |
| `cine_d4_stare` | `cine_d4_stare.ogg` | cine_d4_stare_The Lonely Shepherd.mp3 | 0.49 | 293.3 | 293.8 | +0.1 | cut |
| `cine_d5` | `cine_d5.ogg` | cine_d5_Pink Floyd - Money (2023 Remaster).mp3 | 7.70 | 374.5 | 382.2 | +6.0 | cut |
| `cine_d5_choice` | `cine_d5_choice.mp3` | cine_d5_choice_Don't Worry, Be Happy.mp3 | 0.41 | 231.2 | 231.7 | -0.0 | cut |
| `cine_d5_intro` | `cine_d5_intro.mp3` | cine_d5_intro_Technologic.mp3 | 0.10 | 284.2 | 284.3 | -0.1 | whole song |
| `cine_d5_monitors` | `cine_d5_monitors.mp3` | cine_d5_monitors_Mr. Roboto.mp3 | 2.39 | 331.7 | 334.1 | +14.8 | cut |
| `cine_d6_caught` | `cine_d6_caught.mp3` | cine_d6_caught_Material Girl.mp3 | 0.28 | 240.0 | 240.3 | -0.0 | whole song |
| `cine_d6_choice` | `cine_d6_choice.mp3` | cine_d6_choice_Money for Nothing.mp3 | 84.40 | 422.0 | 506.4 | -0.0 | cut |
| `cine_d6_intro` | `cine_d6_intro.mp3` | cine_d6_intro_Sugar, Sugar.mp3 | 1.53 | 180.5 | 182.0 | -0.0 | cut |
| `cine_d7_intro` | `cine_d7_intro.mp3` | cine_d7_intro_Lux Aeterna.mp3 | 84.00 | 307.0 | 391.0 | +4.7 | cut |
| `cine_d7_monologue` | `cine_d7_monologue.mp3` | cine_d7_monologue_Sweet Dreams (Are Made of This).mp3 | 0.59 | 292.0 | 292.6 | -0.0 | cut |
| `cine_day_start` | `cine_day_start.ogg` | cine_day_start_Singin' in the Rain ｜ Good Mornin' ｜ Warner Bros. Entertainment.mp3 | 0.00 | 205.7 | 205.7 | +8.1 | whole song |
| `end_a` | `end_a.ogg` | end_a_September.mp3 | 0.00 | 215.1 | 215.1 | -0.0 | whole song |
| `end_b` | `end_b.ogg` | end_b_Bill Withers - Lean on Me (Official Audio).mp3 | 0.53 | 259.6 | 260.2 | +8.0 | cut |
| `end_c` | `end_c.ogg` | end_c_ABBA - Money Money Money (Official Lyric Video).mp3 | 0.10 | 187.9 | 188.0 | +0.0 | whole song |
| `end_d` | `end_d.ogg` | end_d_Frank Sinatra - Fly Me To The Moon (Audio) ft. Count Basie And His Orchestra.mp3 | 0.27 | 146.9 | 147.2 | -0.0 | whole song |
| `end_e` | `end_e.ogg` | end_e_Never Gonna Give You Up (2022 Remaster).mp3 | 0.95 | 212.6 | 213.6 | -0.0 | cut |
| `end_f` | `end_f.ogg` | end_f_Kool & The Gang - Celebration.mp3 | 0.00 | 257.4 | 257.4 | -0.0 | whole song |
| `meme_coffin_dance` | `meme_coffin_dance.mp3` | meme_coffin_dance_Astronomia.mp3 | 0.14 | 198.1 | 198.2 | -0.0 | whole song |
| `meme_mannequin` | `meme_mannequin.mp3` | meme_mannequin_Black Beatles.mp3 | 26.60 | 272.6 | 299.2 | -0.0 | cut; LOW CONFIDENCE (match 1.28): the song repeats, check by ear |
| `menu` | `menu.ogg` | menu_Nightcall.mp3 | 0.14 | 256.7 | 256.9 | +0.0 | whole song |
| `mission_basement` | `mission_basement.mp3` | mission_basement_Oxygene (Part IV).mp3 | 0.46 | 245.5 | 246.0 | -0.0 | cut |
| `mission_bike_chase_b` | `mission_bike_chase_b.mp3` | mission_bike_chase_b_Gas Gas Gas.mp3 | 0.76 | 271.0 | 271.8 | -0.0 | cut |
| `mission_boat` | `mission_boat.mp3` | mission_boat_Danger Zone.mp3 | 0.79 | 212.1 | 212.9 | -0.0 | cut |
| `mission_canteen` | `mission_canteen.ogg` | mission_canteen_Careless Whisper.mp3 | 0.26 | 302.3 | 302.6 | -0.0 | whole song |
| `mission_chase` | `mission_chase.ogg` | mission_chase_Chase.mp3 | 1.31 | 504.9 | 506.2 | +0.0 | cut |
| `mission_corridor` | `mission_corridor.ogg` | mission_corridor_Tubular Bells.mp3 | 1.26 | 240.0 | 1529.0 | +0.0 | cut |
| `mission_fight` | `mission_fight.ogg` | mission_fight_Holding Out for a Hero.mp3 | 0.60 | 348.8 | 349.4 | -0.0 | cut |
| `mission_fire_hack` | `mission_fire_hack.mp3` | mission_fire_hack_Disco Inferno.mp3 | 0.25 | 215.4 | 215.6 | -0.0 | whole song |
| `mission_gunfight` | `mission_gunfight.mp3` | mission_gunfight_Bang Bang (My Baby Shot Me Down).mp3 | 1.28 | 158.0 | 159.3 | -0.0 | cut |
| `mission_gunfight_d5` | `mission_gunfight_d5.mp3` | mission_gunfight_d5_Blue (Da Ba Dee).mp3 | 0.05 | 219.6 | 219.6 | -0.0 | whole song |
| `mission_shop` | `mission_shop.mp3` | mission_shop_Barbie Girl.mp3 | 0.77 | 193.3 | 194.0 | -0.0 | cut |
| `mission_sneak` | `mission_sneak.mp3` | mission_sneak_Sneaky Snitch.mp3 | 0.10 | 136.4 | 136.5 | -0.0 | whole song; LOW CONFIDENCE (match 1.09): the song repeats, check by ear |
| `mission_stakeout` | `mission_stakeout.ogg` | mission_stakeout_Secret Agent Man.mp3 | 0.53 | 185.5 | 186.1 | -0.0 | cut |
| `mission_tower` | `mission_tower.mp3` | mission_tower_Thunderstruck.mp3 | 0.92 | 292.1 | 293.0 | -0.0 | cut |
| `mission_typing` | `mission_typing.mp3` | mission_typing_Around the World.mp3 | 0.56 | 429.0 | 429.5 | -0.0 | cut |
| `night_chase` | `night_chase.ogg` | night_chase_Halloween Theme.mp3 | 1.23 | 176.3 | 177.5 | +0.0 | cut |
| `night_escape` | `night_escape.ogg` | night_escape_Turbo Killer.mp3 | 0.10 | 208.9 | 209.0 | +0.0 | whole song |
| `night_stealth` | `night_stealth.ogg` | night_stealth_Stranger Things Theme.mp3 | 1.57 | 324.1 | 325.7 | +0.0 | cut |
| `night_tense` | `night_tense.ogg` | night_tense_It Follows Title.mp3 | 0.59 | 136.5 | 137.1 | -0.0 | cut |
| `roam_day` | `roam_day.ogg` | roam_day_Take On Me.mp3 | 0.44 | 228.1 | 228.5 | +0.0 | cut |
| `roam_night` | `roam_night.ogg` | roam_night_Resonance.mp3 | 0.13 | 212.8 | 213.0 | +0.0 | whole song |
| `seg_d0_exam` | `seg_d0_exam.ogg` | seg_d0_exam_George Thorogood & The Destroyers - Bad To The Bone.mp3 | 14.25 | 294.1 | 308.4 | -0.0 | cut |
| `seg_d0_race` | `seg_d0_race.ogg` | seg_d0_race_DAVE RODGERS ⧸ DEJA VU 【Official Lyric Video】【頭文字D⧸INITIAL D】.mp3 | 38.80 | 139.7 | 178.5 | -0.0 | cut |
| `seg_d1_brawl` | `seg_d1_brawl.ogg` | Nobody - I've Gotta Be Me - cinema..mp3 | 128.16 | 26.9 | 169.5 | -0.1 | cut |
| `seg_d1_chase` | `seg_d1_chase.ogg` | seg_d1_chase_Boots Randolph - Yakety Sax (Audio).mp3 | 1.35 | 122.2 | 123.5 | +3.3 | cut |
| `seg_d2_boss` | `seg_d2_boss.ogg` | Heartbreaker (Remastered) - Pat Benatar.mp3 | 49.55 | 23.8 | 208.5 | -3.4 | cut |
| `seg_d2_chase` | `seg_d2_chase.ogg` | seg_d2_chase_Tokyo Drift (Fast & Furious).mp3 | 11.90 | 243.3 | 255.2 | -1.7 | cut |
| `seg_d3_boss` | `seg_d3_boss.ogg` | Straighten Up And Fly Right - Robbie Williams.mp3 | 9.91 | 22.6 | 156.4 | +1.4 | cut |
| `seg_d3_crates` | `seg_d3_crates.ogg` | seg_d3_crates_Vengaboys - Boom, Boom, Boom, Boom!!.mp3 | 7.15 | 196.3 | 203.4 | +0.0 | cut |
| `seg_d3_gunfight` | `seg_d3_gunfight.ogg` | seg_d3_gunfight_Miserlou.mp3 | 0.55 | 136.8 | 137.3 | -0.1 | cut |
| `seg_d4_brawl` | `seg_d4_brawl.ogg` | Dean Martin - Ain't That A Kick In The Head (Audio) - DeanMartinVEVO.mp3 | 89.38 | 23.9 | 144.9 | +0.4 | cut |
| `seg_d4_escape` | `seg_d4_escape.ogg` | seg_d4_escape_Ghostbusters.mp3 | 11.95 | 233.3 | 245.3 | -1.7 | cut |
| `seg_d5_boss` | `seg_d5_boss.ogg` | The Good Life - Release.mp3 | 24.00 | 23.9 | 166.1 | -1.5 | cut |
| `seg_d5_gunfight` | `seg_d5_gunfight.ogg` | seg_d5_gunfight_Zombie Nation - Kernkraft 400.mp3 | 43.00 | 167.4 | 210.4 | -0.0 | cut; LOW CONFIDENCE (match 1.25): the song repeats, check by ear |
| `seg_d5_hack` | `seg_d5_hack.ogg` | seg_d5_hack_Sandstorm.mp3 | 6.95 | 439.5 | 446.5 | +0.1 | cut; LOW CONFIDENCE (match 1.13): the song repeats, check by ear |
| `seg_d6_chase` | `seg_d6_chase.ogg` | Ring of Fire - Release.mp3 | 107.28 | 23.5 | 184.9 | -0.3 | cut |
| `seg_d6_infiltrate` | `seg_d6_infiltrate.ogg` | seg_d6_infiltrate_Henry Mancini - The Pink Panther Theme (Official Audio).mp3 | 6.45 | 154.4 | 160.9 | +4.7 | cut |
| `seg_d7_finisher` | `seg_d7_finisher.ogg` | Louis Armstrong - What A Wonderful World (Official Video) - LouisArmstrongVEVO.mp3 | 58.51 | 26.5 | 138.8 | +6.7 | cut |
| `seg_d7_floors` | `seg_d7_floors.ogg` | seg_d7_floors_Eye of the Tiger.mp3 | 9.65 | 217.1 | 226.7 | -0.2 | cut |
| `seg_d7_phase1` | `seg_d7_phase1.ogg` | seg_d7_phase1_Edvard Grieg, In the Hall of the Mountain King from ＂Peer Gynt＂.mp3 | 112.97 | 41.5 | 154.5 | -0.0 | cut |
| `seg_d7_phase2` | `seg_d7_phase2.ogg` | Jennifer Rush - The Power Of Love (Official Video) (VOD) - JenniferrushVEVO.mp3 | 153.75 | 15.7 | 297.4 | +0.9 | cut |
| `side_delivery` | `side_delivery.mp3` | side_delivery_Running in the 90s.mp3 | 0.73 | 285.6 | 286.3 | +0.0 | cut |
| `side_drift` | `side_drift.mp3` | side_drift_Night of Fire.mp3 | 1.28 | 317.1 | 318.4 | +0.0 | cut |
| `stage1_race` | `stage1_race.ogg` | stage1_race_Running in the 90s.mp3 | 0.73 | 285.6 | 286.3 | -0.0 | cut |
| `stage2_parking` | `stage2_parking.ogg` | stage2_parking_Gonna Fly Now.mp3 | 1.66 | 167.0 | 168.7 | -0.0 | cut |
| `stage3_classroom` | `stage3_classroom.ogg` | stage3_classroom_Clair de Lune.mp3 | 0.18 | 326.4 | 326.6 | -0.3 | whole song |
| `stage4_vovinam` | `stage4_vovinam.ogg` | stage4_vovinam_Kung Fu Fighting.mp3 | 1.18 | 196.5 | 197.7 | +0.0 | cut |
| `stage5_canteen` | `stage5_canteen.ogg` | stage5_canteen_Flight of the Bumblebee.mp3 | 0.30 | 184.7 | 185.0 | -0.0 | cut |
| `stage6_capstone` | `stage6_capstone.ogg` | stage6_capstone_Harder Better Faster Stronger.mp3 | 0.86 | 223.8 | 224.7 | -0.1 | cut |
| `stage_extra_exam` | `stage_extra_exam.ogg` | stage_extra_exam_Mission Impossible Theme.mp3 | 0.52 | 154.5 | 155.0 | +0.0 | cut |
| `wanted_busted` | `wanted_busted.ogg` | wanted_busted_Bad Boys.mp3 | 0.23 | 229.2 | 229.4 | +0.0 | whole song |

Slots with no original found in the originals folder:

- `mission_bike_chase` (`mission_bike_chase.ogg`, 255.2 s)
- `race_d2_drift` (`race_d2_drift.ogg`, 139.7 s)

`mission_bike_chase` and `race_d2_drift` have no file named after their slot in the originals folder; they were installed
from another slot's song (`race_d2_drift` has the same length as `seg_d0_race`, *Deja Vu*). Run the tool again after
adding an entry to `MANUAL` in `tools/music/recipe.py` to pin them down.
