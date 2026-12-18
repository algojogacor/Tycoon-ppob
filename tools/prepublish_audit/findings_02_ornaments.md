# Pre-Publish 3D World Audit — Category 2: Gapuras, Signs, Halte, Bridges, Poles & Living Props

**Auditor:** `audit-ornaments`  
**Telemetry Source:** `tools/prepublish_audit/world_telemetry.json` (true rotated-part visible AABBs + live `groundTopY` raycasts)  
**Visual Evidence:** `docs/screenshots/audit_before/cat2_gapura_utara.png`, `cat2_gapura_selatan.png`, `cat2_gapura_barat_timur.png`, `cat2_rambu_alun_halte.png`, `cat2_props_floating_sepeda_warungtini.png`, `cat2_jembatan_sawah_tiang.png` (+ cross-checks against `cat3_ruko_fotocopy_pangkas.png` and `cat4_plots_1_2.png`)  
**Idempotent Repair Script:** `tools/prepublish_audit/fix_02_gapura_signs_props.luau`

---

## Executive Summary

Cross-referencing `world_telemetry.json`, the Fase 2 / Stage 0 build scripts (`build_mega_kampung_02_roads_alun2.luau`, `04a_landmarks.luau`, `04b_river_sawah_gapura.luau`, `05a_houses_poles.luau`, `05b_props_trees_horizon.luau`, `07_polish.luau`), and all `cat2_*.png` Edit-mode captures uncovered **8 structural/orientation defects** and **28 prop grounding/overlap defects**:

1. **All 4 Grand Gapuras (`GapuraUtara`, `GapuraSelatan`, `GapuraBarat`, `GapuraTimur`) rotated 90° wrong down the centerlines of their boulevards** (blocking traffic, poking past `±384` `PerimeterBarriers`, and aiming `"SELAMAT JALAN"` / `"SELAMAT DATANG"` sideways instead of along the roads), plus a `0.164°` pitch tilt on `"SELAMAT DATANG"` 3D letters (`uni*`) and a Sawah Tier-3 collision risk at `GapuraTimur (X=358)`.
2. **100% of `Left` faces on `RambuArahKayu_UtaraBarat` & `RambuArahKayu_SelatanTimur` (10 arms) had backwards arrows (`→` pointing 180° into the wooden post)**, plus `16.6°–21.6°` target bearing drift on `RambuArahKayu_SelatanTimur` Arms 2–4 and flat rectangular plank ends without pointer silhouettes.
3. **`HalteAngkot_AlunAlun` rotated 180° backwards (`yaw = -135°`, `LookVector = (+0.707, 0, +0.707)`)**, turning its blank concrete `DindingBelakang` toward the roundabout road and spearing its NE steel post directly through `ExchangePoints.tukang_parkir`'s blue `"PARKIR / TUKAR RECEH"` sign (`cat2_rambu_alun_halte.png`).
4. **`TuguJamKampung` (`09:25` clock box & 3-tier Limasan roof) and `TiangBenderaAlunAlun` (Merah-Putih flag) clipped/buried inside `PohonBeringinAgung`'s outer sphere foliage (`maxZ = 19.61`)**.
5. **All 3 arched river bridges (`JembatanSungaiUtara`, `JembatanSungaiSelatan`, `JembatanSungaiKampungSelatan`) blocked by 1.04-stud vertical concrete `AbutmentBarat`/`AbutmentTimur` walls (`maxY = 1.22` vs road `topY = 0.18..0.22`)**, plus buried `DekSaung` floors on `SaungPetani_Utara`/`Selatan` (`topY = 0.45..0.55` below `PelataranSaung = 0.57`) and flooded rice stalks (`HamparanPadi`) growing straight through `SaungPetani_TerasAtas`.
6. **All 44 pole flyers (`BrosurTiang_1..44`) floating ~2 studs in mid-air away from wooden pole trunks and all 216 overhead cables (`KabelListrik`) terminating in empty air off the crossarms** (caused by `placeCached` centering `TiangListrik_Template:GetBoundingBox()`, which is shifted ~2 studs outward by the overhanging streetlamp arm), **14 gang poles (`TiangListrik_31..44`) standing inside open `SelokanGangWarga` drainage ditches (`Z = ±149.2`)**, and **2 boulevard poles (`TiangListrik_1`, `TiangListrik_11`) photobombing `GapuraSelatan` and `GapuraBarat` center sightlines**.
7. **`PropertiHidup` (`73` models): `20` FLOATING (`+0.30..+0.34` studs over `Baseplate` `topY = -0.08`) and `8` SUNK (`-0.33..-0.82` studs)** — including `KebunPekarangan_BaratTengah (-324, -64)` built straight across the asphalt highway `JalanRaya_Selatan_Barat`, `SepedaKeranjang_7` buried inside `PulauTamanOlahraga.BataPulau`, `KucingKampung_8/9/11` buried inside Creator Store house foundations, `BangkuJalan_7/8` overhanging open gang ditches, and plot scooters `MotorWargaParkir1` floating `+0.02..+0.026` studs above `PlotGround` across `Plot_1..Plot_6`.
8. **Landmark grounding & underground outlier hygiene (`RukoFotocopyDanLaundry` `-12.51` hidden/sunk outlier cleanup + `+0.28..+0.34` float on `RukoFotocopyDanLaundry`, `RukoAgenGalonDanElpiji`, `WartegBahariKampung`, `RukoPangkasDanKelontong`, `AngkotParkir_Utara`, `GerobakBaksoLapangan`, `Poskamling_GgMelati`)**, resolved via outlier removal, concrete commercial forecourt aprons (preserving interior Y coordinates for `audit-interiors`), and visible-AABB ground seating.

---

## Detailed Findings & Exact Fixes by Sub-Category

### 1. Grand Village Gapuras (`Workspace.Map.Environment.SungaiSawahDanGapura`)

| Model | Before Center & Yaw | Before World Span (`X × Y × Z`) | Road Corridor | Defect Found | Repair Applied in `fix_02` |
|---|---|---|---|---|---|
| `GapuraUtara` | `(0, 13.37, 358)`, `yaw = 0°` | `4.56 × 26.34 × 56.55` | `JalanRaya_Utara` (`X = -11..11`, N-S) | Rotated 90° along road centerline; N pillar pokes to `Z = 386.28` past `Barrier_North (384)`; `"SELAMAT JALAN"` faces `-X` sideways. | Rotate **`-90°`** around Y via `uni004A` (`'J'`) vector alignment so pillars span `X = ±24.3` across boulevard (`35.9`-stud clear arch), `"SELAMAT JALAN"` faces South `(0,0,-1)` L-to-R, `"SELAMAT DATANG"` faces North `(0,0,+1)` L-to-R; level `0.164°` letter pitch; add cobblestone plinths `AlasPondasi_GapuraUtara_W/E` (`topY = 0.20`). |
| `GapuraSelatan` | `(0, 13.37, -358)`, `yaw = -180°` | `4.56 × 26.34 × 56.55` | `JalanRaya_Selatan` (`X = -11..11`, N-S) | Rotated 90° along road centerline; S pillar pokes to `Z = -386.28` past `Barrier_South (-384)`; `"SELAMAT JALAN"` faces `+X` sideways. | Rotate **`-90°`** around Y so pillars span `X = ±24.3`, `"SELAMAT JALAN"` faces North `(0,0,+1)` L-to-R, `"SELAMAT DATANG"` faces South `(0,0,-1)` L-to-R; level letter pitch; add cobblestone plinths (`topY = 0.20`). |
| `GapuraBarat` | `(-358, 12.64, 52)`, `yaw = +90°` | `53.41 × 24.87 × 4.31` | `JalanRaya_Utara_Barat_Far` (`Z = 43..61`, E-W) | Rotated 90° along E-W road centerline; W pillar pokes to `X = -384.70` past `Barrier_West (-384)`; `"SELAMAT DATANG"` faces `-Z` sideways. | Rotate **`+90°`** around Y so pillars span `Z = 52 ± 23.0` across E-W road, `"SELAMAT JALAN"` faces East `(+1,0,0)` L-to-R, `"SELAMAT DATANG"` faces West `(-1,0,0)` L-to-R; level letter pitch; add cobblestone plinths (`topY = 0.20`). |
| `GapuraTimur` | `(358, 12.64, 52)`, `yaw = -90°` | `53.41 × 24.87 × 4.31` | `JalanRaya_Utara_Timur2` (`Z = 43..61`, E-W) | Rotated 90° along E-W road centerline (`cat2_jembatan_sawah_tiang.png` background); at `X = 358`, spanning `Z = 25.3..78.7` would clip into `SawahTeraseringKampung` Tier 3 (`X = 340..370`, `Z <= 34` & `Z >= 72`, `Y = 3.15..4.60`). | Rotate **`+90°`** around Y and shift center to **`(372.4, 12.64, 52)`** (`X = 370.25..374.55`, 100% clear of Sawah `X <= 370`, over `JalanRaya_Utara_Timur2`, 9.45 studs inside `Barrier_East = 384`), `"SELAMAT JALAN"` faces West `(-1,0,0)` L-to-R; level letters; add plinths (`topY = 0.20`). |

*Note on `maxTiltDeg = 90°` reported on Gapuras:* Telemetry confirmed those 4 parts per Gapura (`span = 0.28 × 0.62 × 5.83` at `Y = 10.5` and `Y = 21.8`) are completely flat horizontal decorative red frame bars authored with `LookVector = (0, -1, 0)`. Vertical pillars had only `0.028°` drift and `"SELAMAT DATANG"` `uni*` letters had `0.164°` pitch, both leveled to `0.000°` in `fix_02`, with `CanCollide = false, CanQuery = false` on all 25 `uni*` letters per Gapura.

---

### 2. Multi-Arm Directional Signposts (`RambuArahKayu_UtaraBarat` & `RambuArahKayu_SelatanTimur`)

- **Root Cause of Backwards Arrows:** In `build_mega_kampung_02_roads_alun2.luau` lines 441–444, each plank extends outward along local `-Z` (`plank.CFrame.LookVector`) and mounts identical text `"<DEST> →"` on both `Enum.NormalId.Right` and `Enum.NormalId.Left`.
  - Viewing `Enum.NormalId.Right` (`+X` face, looking `-RightVector`): viewer's right hand is `(-RightVector) × UpVector = +LookVector` (plank tip = target direction), so `"→"` points **correctly**.
  - Viewing `Enum.NormalId.Left` (`-X` face, looking `+RightVector`): viewer's right hand is `(+RightVector) × UpVector = -LookVector` (back into the wooden post!), so `"→"` pointed **180° backwards** on all 10 `Left` faces!
- **Target Bearing Corrections & Silhouette Fix:**
  - `RambuArahKayu_UtaraBarat (-16.5, 0.30, 14.5)`: yaws refined to **`150°`** (`Gg. Masjid & Musholla Agung`), **`-132°`** (`Pasar & Bank Tukar Uang`), **`100°`** (`Lap. Tenis & Taman Jogging`), **`56°`** (`Gg. Melati & Balai Desa`), **`-161°`** (`Gg. Kenanga & Loket #2`).
  - `RambuArahKayu_SelatanTimur (16.5, 0.30, -14.5)`: corrected `16.6°–21.6°` bearing drifts to **`-93°`** (`Gg. Sawah, Sungai & Sawah`), **`-10°`** (was `-25°`, `Gg. Mawar & Loket #4`), **`+48°`** (was `+30°`, `Gg. Cempaka & SD Negeri`), **`-132°`** (was `-155°`, `Warung Bu Tini & Pasar`), **`-123°`** (`Lap. Bulutangkis Warga`).
  - Updated all 10 `Right` faces to `"<DEST> →"`, all 10 `Left` faces to **`"← <DEST>"`**, and added painted wooden chevron pointer tips (`UjungPanah_1..5`, `CanCollide = false, CanQuery = false`) at the `-Z` outer end of every plank.

---

### 3. Alun-Alun Ornaments (`HalteAngkot_AlunAlun`, `TuguJamKampung`, `TiangBenderaAlunAlun`, `PortalGang_*`)

- **`HalteAngkot_AlunAlun`:**
  - **Before:** Placed at `(33.5, 0.26, 33.5)` with `yaw = -135°` (`LookVector = (+0.707, 0, +0.707)`), turning its solid concrete `DindingBelakang` toward `BundaranAsphaltRing`, hiding `PapanHalte`, overhanging `Baseplate (-0.08)` behind `AlunPromenadeSeg (r = 48.5)`, and colliding into `ExchangePoints.tukang_parkir (42.5, 4.33, 32.5)` (`cat2_rambu_alun_halte.png` right edge).
  - **Fix:** Rotated 180° to **`yaw = +45°`** (`LookVector = (-0.707, 0, -0.707)` facing `BundaranAsphaltRing` and camera `cat2_04`) at **`(31.2, 0.26, 32.8)`** (`r = 45.27`, centered on `AlunPromenadeSeg`, `4.9` studs clear of `tukang_parkir` and `2.14` studs clear of `JalanRaya_Utara_Timur1`), with `LantaiHalte` plinth deepened to `minY = -0.10..topY = 0.44` (`0.00` gap).
- **`TuguJamKampung` & `TiangBenderaAlunAlun` vs `PohonBeringinAgung`:**
  - **Before:** `PohonBeringinAgung` (`maxZ = 19.61`) engulfed `TuguJamKampung` (`Z = 12.9..19.1`) across the `09:25` clock dials and Limasan roof, and completely swallowed `TiangBenderaAlunAlun` (`(-10.5, 0.30, 11.8)`, `Y = 0.30..17.8`).
  - **Fix:** Scaled `PohonBeringinAgung` cleanly to `0.74x` (still ~30 studs tall, `maxZ <= 13.8`, grounded at `Y = 1.55` inside `PlanterBata`) and moved `TiangBenderaAlunAlun` beside `TuguJamKampung` at **`(-7.2, 0.30, 16.2)`** (`14.2`-stud mast) so all 4 `09:25` clock faces and the Merah-Putih flag appear unobstructed in `cat2_rambu_alun_halte.png`.
- **`PortalGang_*` (All 6 Gang Entrances):**
  - Verified `bottomGap = 0.00`, `topPipeMinY = 11.38` (`11.16`-stud vertical clearance above `0.22` gang cobble), `0°` tilt, and accurate across-gang facing on all 6 portals; enforced `CanCollide = false, CanQuery = false` on `PlangNamaGang`.

---

### 4. Bridges, Fishing Pier, & Terraced Sawah (`SungaiSawahDanGapura`)

- **3 Arched River Bridges (`JembatanSungaiUtara`, `JembatanSungaiSelatan`, `JembatanSungaiKampungSelatan`):**
  - **Before:** `AbutmentBarat (X = 235.2)` and `AbutmentTimur (X = 268.8)` had `maxY = 1.22` (`CanCollide = true`) across the full roadway width, forming a **1.04-stud vertical concrete barrier** at both ends of every bridge (`cat2_jembatan_sawah_tiang.png`).
  - **Fix:** Reshaped `AbutmentBarat` (`X = 237.2`) and `AbutmentTimur` (`X = 266.8`) into flush cobblestone road-to-ramp thresholds (`topY = 0.21`), placing raised decorative stone cheek-bollards (`PilarTanggul_*`, `topY = 1.255`) strictly outside the traffic lane (`zPos ± (bridgeWidth*0.5 + 0.55)`).
- **`DermagaPemancingKayu`:** Verified riverbed pilings (`minY = -0.80`) and deck (`topY = 0.85`); set `CanCollide = false, CanQuery = false` on small fishing props (`EmberUmpan`, `KotakIkan`).
- **`SaungPetani_Utara`, `SaungPetani_Selatan`, & `SaungPetani_TerasAtas`:**
  - **Before:** `SaungPetani_Utara` (`DekSaung topY = 0.45`) and `SaungPetani_Selatan` (`topY = 0.55`) had their wooden front decks buried underneath `PelataranSaung` (`topY = 0.57`); `SaungPetani_TerasAtas` on Tier 2 (`Y = 1.75`) sat directly inside flooded `AirSawah` and `1.45`-stud `HamparanPadi` rice stalks (`isSaungSlot` in `04b` only checked `tIdx == 1`).
  - **Fix:** Lifted `SaungPetani_Utara` and `SaungPetani_Selatan` so `DekSaung topY = 0.64` (`+0.07` crisp wooden step above `PelataranSaung`), lifted `SaungPetani_TerasAtas` to `DekSaung topY = 1.92`, removed overlapping `HamparanPadi` stalks inside its footprint, and converted its underlying `AirSawah` pad into dry earthen `PelataranSaung_Atas`.

---

### 5. Utility Poles, Overhead Cables & Street Flyers (`TiangDanKabel`)

- **Floating Flyers (`44/44`) & Detached Overhead Cables (`216/216`):**
  - **Root Cause:** `TiangListrik_Template` includes a ~4-stud overhanging streetlamp arm, shifting `GetBoundingBox()`'s XZ center ~2 studs away from the vertical wooden pole trunk. `05a_houses_poles.luau` placed `BrosurTiang_k` and `KabelListrik` endpoints at the bounding-box target `(pt[1], pt[2])` rather than the actual wooden trunk and crossarm insulators (`cat2_jembatan_sawah_tiang.png`, `cat2_gapura_utara.png`).
  - **Fix:** `fix_02` detects each pole's true vertical wooden trunk part and top ceramic pin insulators (`Y > 29.8`), pins all `44` `BrosurTiang_*` flush against the wooden trunk surface facing the road/gang (`CanCollide = false, CanQuery = false`), and rebuilds all `216` `KabelListrik` catenary segments directly between parallel ceramic insulator tips (using minimum-chord pairing so wires never cross).
- **14 Ditch Poles (`TiangListrik_31..44`) & 2 Gapura-Sightline Poles (`TiangListrik_1`, `TiangListrik_11`):**
  - Shifted `TiangListrik_31..37` (`Z = +149.2 -> +147.55`) and `TiangListrik_38..44` (`Z = -149.2 -> -147.55`) out of `SelokanGangWarga`'s open water channels onto solid verge (dodging any `JembatanSelokan` house driveway culverts), shifted `TiangListrik_1` (`Z = -330 -> -300`) and `TiangListrik_11` (`X = -335 -> -304`) out of `cat2_02`/`cat2_03` Gapura center sightlines, and grounded all `44/44` poles flush to live `groundTopY`.

---

### 6. Living Props (`PropertiHidup`, 73 Models), Plot Vehicles (`Plot_1..Plot_6`), & Landmark Grounding

- **Relocated Overlapping / Buried Props (`9` models):**
  - `KebunPekarangan_BaratTengah`: moved from `(-324, -64)` (where `Z = -78.1..-49.9` blocked half of `JalanRaya_Selatan_Barat`!) to zero-overlap SW village garden lot **`(-250, -310)`**.
  - `SepedaKeranjang_7`: moved from `(-204, 60)` (buried `-0.605` studs inside `PulauTamanOlahraga.BataPulau`) to **`(-204.4, 67.6)`** on `ApronPenontonTenis`.
  - `KucingKampung_8`, `KucingKampung_9`, `KucingKampung_11`: moved out of Creator Store house foundations (`RumahCS_Masjid_1`, `Kenanga_1`, `Cempaka_1`, where `bottomGap` was `-0.55..-0.82`) onto front gang verges **`(-126, 162.4)`**, **`(126, 162.4)`**, and **`(-126, -162.4)`**.
  - `BangkuJalan_7/8` & `TongSampahJalan_7/8`: shifted from `Z = ±148.0` (overhanging `SelokanGangWarga`) to **`Z = ±146.2`** onto dedicated cobblestone bench pads `AlasBangkuGang_1/2`.
- **Universal Ground Seating (`73/73` `PropertiHidup` + `12/12` Plot Vehicles):**
  - Seated all `20` floating `PropertiHidup` props (`JemuranWarga_2..6, 9..12`, `StokGasGalon_2, 3`, `MotorWargaKampung_2..4`, `SepedaKeranjang_2, 14`, `BangkuJalan_7, 8`, `TongSampahJalan_7, 8`) and all remaining props (`SepedaKeranjang_1, 3..6, 8, 9`, `KucingKampung_1..12`, `GentongAirMusholla`, `PenjahitTerasKontrakan`) to exact `groundTopY` (`|bottomGap| <= 0.005`).
  - Seated `MotorWargaParkir1` (`bottomGap +0.020..+0.026 -> 0.000`) and `SepedaTerasLoket` (`0.000`) on `PlotGround (topY = 0.42)` across all 6 plots (`Plot_1..Plot_6`).
- **Landmark Underground Outliers & Commercial Forecourt Aprons:**
  - Scanned all `LandmarksKampung` and `PropertiHidup` descendants (including `Transparency >= 0.95` parts omitted by visible-only telemetry) to remove/clamp any underground outlier (`minY < -0.55`, catching `RukoFotocopyDanLaundry`'s `-12.51` outlier part).
  - Added concrete commercial forecourt aprons `PelataranRukoUtaraBarat` + driveway culverts `JembatanRukoUtara_68/118` (`topY = 0.20`, grounding `RukoFotocopyDanLaundry` & `RukoAgenGalonDanElpiji` without shifting interior coordinates), `PelataranNiagaAlunBarat` (`topY = 0.20`, grounding `WartegBahariKampung`, `RukoPangkasDanKelontong` & their front props), and `PelataranBaksoBangFikri` (`topY = 0.26`, grounding `GerobakBaksoLapangan`), plus live ground-seating on `AngkotParkir_Utara`, `AngkotParkir_Barat`, `Poskamling_GgMelati`, `BangkuWarungBuTini`, and `BangkuPenontonBadminton`.
- **Guardrail Enforcement:**
  - `0` scripts (`LuaSourceContainer`) in all touched containers; `Anchored = true` on `100%` of `BasePart`s; `CanCollide = false, CanQuery = false, CanTouch = false` on all small props (bicycles, scooters, cats, clotheslines, gas/gallon racks, trash cans, pots, flyers, overhead cables, 3D Gapura letters, signboards, `GentongAirMusholla`, `PenjahitTerasKontrakan`, and plot vehicles) and `Seat.Disabled = true` on decorative benches.
