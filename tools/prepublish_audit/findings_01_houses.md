# Pre-Publish Audit Report — Category 1: Citizen Houses (`RumahWarga`) & Kampung Yards (`PolishingGangWarga`)

## 1. Executive Summary

We audited all **42 residential citizen houses** under `Workspace.Map.Environment.RumahWarga`, their **42 perimeter yards, gates, and culvert bridges** under `Workspace.Map.Environment.PolishingGangWarga`, and adjacent `PepohonanKampung` / `PropertiHidup` interactions using:
- Live Edit-mode world telemetry (`tools/prepublish_audit/world_telemetry.json`, true rotated-part visible AABBs & raycast `groundTopY = -0.08` on `Baseplate`),
- All 6 Category 1 wide-angle BEFORE captures (`docs/screenshots/audit_before/cat1_*.png`) staged with a `5.5`-stud R15 citizen dummy and red `5.5`-stud scale ruler,
- Source build scripts (`build_mega_kampung_05a_houses_poles.luau`, `build_mega_kampung_05b_props_trees_horizon.luau`, `build_mega_kampung_07_polish.luau`, `01_yards_and_culverts.luau`, `03b_visual_micro_polish.luau`).

### Key Systemic Defects Found (Before Repair)
| Audit Dimension | Requirement | Before State (Measured in Telemetry & Screenshots) | Repair in `fix_01_houses_and_yards.luau` |
|---|---|---|---|
| **R15 Doorway Height** | `>= 6.80` studs (vs `5.5`-stud R15) | **0 / 42 houses passed cleanly**: `RumahCS_Type2` = **`4.04` studs**; `RumahCS_Type3` wall = **`4.75` studs** (shorter than R15!); `RumahCS_Type1` side-porch opening ≈ **`5.5` studs**; `RumahLimasan` `PintuUtama` = **`6.40` studs**; `RumahTingkat` `DaunPintuJati` = **`6.60` studs** & `PintuBalkon` = **`6.40` studs**; `Kontrakan3Pintu` `PintuUnit_1..3` = **`6.60` studs**; `RumahBetawi` `PintuRumah` = **`6.60` studs** (+ `ACOutdoor` `1.60` stud false-positive `"door"` match). | **42 / 42 houses upgraded to `>= 6.95–7.15` studs** (`KusenPintu` frames `7.45–7.51` studs; door width `3.00–3.60` studs; `ACOutdoor` renamed `UnitAC_Luar`). |
| **Ground Seating** | `\|minY - groundY\| <= 0.15` studs | **42 / 42 houses floated at `minY = +0.22`** (`bottomGap = +0.30` studs above `Baseplate` `-0.08`, and `+0.08` air gap above `PelataranHalaman` `+0.14`); `RumahCS_Type3` had `176°` tilted roof wedges causing unrotated AABB checks to read `-0.84`. | **42 / 42 houses seated to true rotated `minY = +0.01`** (`+0.09 <= 0.15` vs `Baseplate -0.08` AND `-0.13 <= 0.15` embedded cleanly into `PelataranHalaman +0.14`, `0` surfaces at `topY = 0.00`). |
| **Street Orientation & Gate Sync** | Front facade & yard gate face true adjacent street/gang | **29 / 42 houses had backwards/sideways facades or mismatched yard gates**: `10/12` `RumahTingkat` & `4/8` `Kontrakan3Pintu` faced 180° into backyards/hills (`+Z` template front treated as `-Z`); `RumahBetawi_SawahUtara/Selatan` (`yaw = -90`) faced `+X` into the river (`SawahSelatan` also encroached `2.0` studs onto `Gg. Mawar`); `RumahLimasan_BaratTgh/BaratSel` (`yaw = +90`) faced `-X` out of the map; `RumahCS_Masjid_1` & `Mawar_1` showed blank side walls to their gang (`cat1_rumah_cs_masjid1.png`, `cat1_gang_panorama_warga.png`); corner houses (`RumahLimasan_Utara2` in `cat1_rumah_limasan_betawi.png`, `Kontrakan3Pintu_SawahN/S`, etc.) had `PolishingGangWarga` build a solid closed fence across their front door while putting the gate on a side wall. | **42 / 42 houses face their true street/gang**, and `PolishingGangWarga` builds every yard's open front gate, pillars, dusk lantern, `JembatanSelokan` culvert, and stepping stones on that **exact same `frontDir` & `streetEdge`** (`100%` door-to-gate alignment). |
| **Roof / Wall Proportions & Art Quality** | Warm Indonesian kampung (`roblox-loket-art`), non-blank walls, no `Brick` roofs | `RumahCS_Type3` (`217` parts, `41.5 × 7.9 × 14.5`) was a miniature yellow dollhouse; `RumahCS_Type2` (`156` parts, `maxY = 9.87`) lost its scripted texture pack when sanitized, leaving raw grey concrete slabs & brick-material roof wedges shorter than its own `7.75`-stud yard pergola (`cat1_rumah_cs_kenanga1.png`); `RumahCS_Type1` (`158` parts) had brick-material roof blocks and 3 windowless walls (`cat1_gang_panorama_warga.png`). | Rebuilt all 8 `RumahCS_*` into **3 distinct, authentic Indonesian R15 kampung archetypes** (~30 parts each, cutting ~1,130 BaseParts for mobile FPS): *Rumah Kampung Serambi Batu*, *Rumah Pelana Beranda Kayu*, and *Rumah Perumahan Kuning Teras Taman*, with windows on front & sides, house number plaques, louvers, and `Slate`/`Metal` roofs. |
| **Tree, Fence & Prop Collisions** | `0` trees through roofs, `0` double fences, `0` fence-sliced props | Shade trees at `(96, -132)` and `(-96, -132)` pierced straight through the roofs of `RumahCS_Mawar_2` (`cat1_rumah_cs_mawar2.png`, `cat1_gang_panorama_warga.png`) and `RumahCS_Cempaka_2`; palm `(42, 326)` clipped `RumahBetawi_UtaraLuarE`; `RumahBetawi_*` had an internal front fence trapped inside `PolishingGangWarga`'s outer fence (`cat1_rumah_limasan_betawi.png`); `JemuranWarga_1/3/7/8/9..12` straddled yard side fences (`cat1_rumah_tingkat_kontrakan.png`, `cat1_rumah_cs_masjid1.png`). | Encroaching roof trees relocated cleanly outside house footprints; redundant internal fence removed from `RumahBetawi_*`; yard side bounds auto-expand around `PropertiHidup` clotheslines/racks and inset planters clear of `KucingKampung_8/9/11`. |

---

## 2. Detailed Findings by Architectural Family (All 42 Houses)

### A. `RumahCS_Type3` — `RumahCS_Mawar_2` `(112, -124)` & `RumahCS_Cempaka_2` `(-112, -124)` (2 Houses)
- **Visual & Telemetry Evidence (`cat1_rumah_cs_mawar2.png`, `cat1_gang_panorama_warga.png`):**
  - Measured `size = [41.536, 7.920, 14.534]`, `minY = 0.22`, `maxY = 8.14`, wall height **`4.75` studs** (shorter than the `5.5`-stud R15 citizen dummy!), `217` BaseParts each, `maxTiltDeg = 175.999` (inverted roof wedges that produced `-0.84` on unrotated bounding boxes), `0` named door/window parts.
  - Oriented sideways (`-X` courtyard) instead of facing `-Z` (`Gg. Mawar` / `Gg. Cempaka` at `Z = -150`).
  - `PepohonanKampung` shade trees at `(96, -132)` and `(-96, -132)` grew directly through the yellow walls and roofs.
  - **Why uniform scaling fails:** Scaling uniformly by `1.65x` to reach a `>= 6.8`-stud doorway turns its `41.54`-stud span into **`68.5` studs**, exceeding lot bounds and colliding with `RumahBetawi_MawarDepan` (`Z = -100`) or `Gg. Mawar` (`Z = -150`).
- **Fix Applied:**
  - Replaced both models cleanly with **`buildRumahPerumahanKuning`** (`~30` BaseParts, `0` scripts, `24.6 × 15.5 × 17.6` studs), honoring the signature sunny yellow + crimson-terracotta accent column & front flower-box motif at true R15 proportions: wall height `10.4` studs, `PintuUtama` **`3.4 × 7.15` studs** (`KusenPintu` `3.96 × 7.51`), front picture window + terrace window + side/rear windows (`h = 3.6–4.0` studs), facing **`-Z`** onto `Gg. Mawar` / `Gg. Cempaka`, grounded at `minY = 0.01`, with roof-piercing trees relocated outside the house footprint.

### B. `RumahCS_Type2` — `RumahCS_Kenanga_1` `(132, 188)`, `RumahCS_Sawah_2` `(208, -18)`, `RumahCS_Cempaka_1` `(-132, -188)` (3 Houses)
- **Visual & Telemetry Evidence (`cat1_rumah_cs_kenanga1.png`):**
  - Measured `size = [22.773, 9.652, 30.776]`, `maxY = 9.872`, `156` BaseParts each, doorway height **`4.04` studs** (`27%` shorter than an R15 avatar!).
  - Stripping its 6 embedded texture scripts during Stage 0 security sanitization left bare grey concrete roof planes and `Brick`-material roof wedges, sitting visibly lower than the `7.75`-stud wooden yard trellis in front of it.
  - `RumahCS_Kenanga_1` (`yaw = -90`, facing `+X`) and `RumahCS_Sawah_2` (`yaw = -90`, facing `+X` toward the river) faced away from `Gg. Kenanga` (`-Z`) and `Gg. Sawah` (`-X`).
  - Uniform `1.70x` scaling (`52.3 × 38.7` studs) would push `RumahCS_Sawah_2` into the river (`X = 232`) and into `RumahCS_Sawah_1` (`Z = +4.9`).
- **Fix Applied:**
  - Replaced all 3 with **`buildRumahPelanaKampung`** (`~32` BaseParts, `0` scripts, `24.0 × 15.6 × 18.0` studs): authentic Indonesian pitched gable tile roof (`WedgePart` `Slate` tiles + ridge cap), shaded full-width timber veranda (`TiangBeranda` + balustrade + `Y = 9.25` metal awning), `PintuUtama` **`3.5 × 7.15` studs**, 4 framed glass windows (`h = 3.6–3.7` studs), distinct warm palettes, grounded at `minY = 0.01`, facing **`-Z` (`Gg. Kenanga`)**, **`-X` (`Gg. Sawah`)**, and **`+Z` (`Gg. Cempaka`)**, and removed the obsolete blank-wall trellis bandage.

### C. `RumahCS_Type1` — `RumahCS_Masjid_1` `(-132, 187.5)`, `RumahCS_Sawah_1` `(208, 18)`, `RumahCS_Mawar_1` `(132, -188)` (3 Houses)
- **Visual & Telemetry Evidence (`cat1_rumah_cs_masjid1.png`, `cat1_gang_panorama_warga.png`):**
  - Measured `size = [26.208, 12.320, 16.352]`, `158` BaseParts each, `Brick` material applied to roof slopes, and front porch located on `+X` local (`RightVector`) rather than `±Z` local.
  - As a result, `RumahCS_Masjid_1` (`yaw = 180`) aimed its side porch & `< 6.0`-stud doorway `-X` into its left brick fence while presenting a windowless blank wall to `Gg. Masjid` (`-Z`); `RumahCS_Mawar_1` (`yaw = 180`) presented a windowless mint box to `Gg. Mawar` (`+Z`, clearly visible in `cat1_gang_panorama_warga.png` left); and `RumahCS_Sawah_1` (`yaw = -90`) aimed its porch `+Z` instead of `-X` (`Gg. Sawah`).
- **Fix Applied:**
  - Replaced all 3 with **`buildRumahKampungSerambi`** (`~30` BaseParts, `0` scripts, `24.2 × 14.8 × 17.0` studs): signature mint/sage/cream kampung facade with stone-column front portico (`Serambi Depan`), stepped 3-tier `Slate` Limasan roof, `PintuUtama` **`3.4 × 7.15` studs**, framed windows on all 4 elevations, veranda bench, house plaque, and warm lantern, facing **`-Z` (`Gg. Masjid`)**, **`-X` (`Gg. Sawah`)**, and **`+Z` (`Gg. Mawar`)** at `minY = 0.01`.

### D. `RumahTingkat_*` — 12 Two-Story Balcony Houses w/ Orange Water Tower
- **Visual & Telemetry Evidence (`cat1_rumah_tingkat_kontrakan.png`, `cat1_rumah_cs_kenanga1.png`, `cat1_gang_panorama_warga.png`):**
  - **Door Heights:** `DaunPintuJati` = **`6.60` studs** (`< 6.80`, inside `KusenPintu` `7.20` studs) and 2nd-floor `PintuBalkon` = **`6.40` studs** (`< 6.80`).
  - **Ground Seating:** `minY = 0.22` (`bottomGap = +0.30 > 0.15` above `Baseplate -0.08`).
  - **Orientation:** Because `RumahTingkat_Template`'s front balcony & `DaunPintuJati` sit on **`+Z` local (`-LookVector`)**, **10 of 12** instances faced backwards or into neighbor side walls:
    - `UtaraBarat1` `(-42, 240)`, `UtaraBarat2` `(-126, 240)`, `UtaraTimur1` `(44, 240)`, `UtaraTimur2` `(132, 240)`: faced `-Z` (backyards) instead of **`+Z` (`Gang_UtaraLuar`)** — seen directly in `cat1_rumah_tingkat_kontrakan.png` left foreground where the R15 dummy stood facing a blank rear wall!
    - `MawarLuar1` `(44, -240)`, `MawarLuar2` `(132, -240)`, `CempakaLuar1` `(-44, -240)`, `CempakaLuar2` `(-132, -240)`: faced `+Z` (backyards) instead of **`-Z` (`Gang_SelatanLuar`)**.
    - `KenangaTimur` `(208, 186)`: faced `+Z` (into `Kontrakan3Pintu_SawahN`'s side wall) instead of **`-Z` (`Gg. Kenanga`)**.
    - `SawahSelatan` `(208, -88)`, `BaratUtara` `(-318, 188)`, `BaratSelatan` `(-318, -188)`: faced `-X` / `+X` (`Gg. Sawah` / `Gang_BaratLuar`), while `01_yards_and_culverts.luau` placed their yard gates on `+Z` / `-Z`, walling off their front doors.
- **Fix Applied:**
  - In-place idempotent upgrader stretches `DaunPintuJati` to **`7.05 × 3.10` studs** (`KusenPintu` **`7.45 × 3.85` studs**) and `PintuBalkon` to **`6.95 × 3.25` studs**, dynamically measures `(DaunPintuJati.Position - modelCenterXZ)` to rotate every house onto its exact `frontDir`, seats `minY = 0.01`, and aligns all 12 yard gates & culverts to the front door.

### E. `Kontrakan3Pintu_*` — 8 Three-Door Indonesian Rowhouses
- **Visual & Telemetry Evidence (`cat1_rumah_tingkat_kontrakan.png`, `cat1_gang_panorama_warga.png`):**
  - **Door Heights:** All 24 unit doors (`PintuUnit_1..3`) measured **`6.60 × 2.80` studs** (`< 6.80` studs, inside a `9.20`-stud wall).
  - **Ground Seating:** `minY = 0.22` (`bottomGap = +0.30 > 0.15`).
  - **Orientation & Gate Sync:** `Kontrakan3Pintu_Template`'s 3 doors sit on **`+Z` local (`-LookVector`)**:
    - `Utara1` `(-84, 294)` & `Utara2` `(84, 294)`: `yaw = 0` pointed the 3 doors `+Z` into the northern hills and showed a blank white back wall to `Gang_UtaraLuar` (`cat1_rumah_tingkat_kontrakan.png` right, and separated `Utara1`'s front terrace from `PenjahitTerasKontrakan` at `(-88, 282)`!). Rotated **180° to face `-Z` (`Gang_UtaraLuar`)**.
    - `Selatan1` `(84, -294)` & `Selatan2` `(-84, -294)`: `yaw = 180` pointed the 3 doors `-Z` into the southern hills. Rotated **180° to face `+Z` (`Gang_SelatanLuar`)**.
    - `SawahN` `(208, 232)` & `SawahS` `(208, -232)`: 3 doors already faced **`-X` (`Gg. Sawah`)**, but `01_yards_and_culverts.luau` had placed their gates on `+Z` / `-Z` side walls. Synchronized yard gates & culverts to **`-X` (`Gg. Sawah`)**.
    - `Barat1` `(-322, 108)` & `Barat2` `(-322, -108)`: faced **`+X` (`Gang_BaratLuar`)** with `+X` gates (retained orientation, upgraded doors & ground seating).
- **Fix Applied:**
  - All 24 `PintuUnit_1..3` doors raised to **`7.05 × 3.00` studs** (+ surrounding frames/canopies adjusted cleanly), all 8 rowhouses oriented toward their street with `minY = 0.01`, and yard side fences expanded to enclose `JemuranWarga_9..12` (`|X| = 62`) without clipping.

### F. `RumahLimasan_*` — 8 Javanese Timber & 3-Tier Terracotta Limasan Houses
- **Visual & Telemetry Evidence (`cat1_rumah_limasan_betawi.png`):**
  - **Door Height:** `PintuUtama` measured **`6.40 × 3.60` studs** (`< 6.80` studs), with `9.2`-stud wall & `8.8`-stud veranda posts.
  - **Ground Seating:** `minY = 0.22` (`bottomGap = +0.30 > 0.15`).
  - **Orientation & Gate Sync:**
    - `BaratTgh` `(-322, 16)` & `BaratSel` `(-322, -22)`: `yaw = +90` pointed `-Z` local toward **`-X` (out into the western border hills)** while gates were put on `+Z` / `-Z`. Rotated to **`yaw = -90` (`+X`, facing `Gang_BaratLuar`)** with `+X` gates & culverts.
    - `Utara1` `(-144, 296)` & `Utara2` `(144, 296)`: faced `-Z` (`Gang_UtaraLuar`), but `01_yards_and_culverts` had put their gates on `-X`/`+X` (`Gg. Melati` / `Gg. Sawah`), leaving a closed wooden fence right in front of `RumahLimasan_Utara2`'s porch & R15 dummy in `cat1_rumah_limasan_betawi.png`! Synchronized gates & culverts to **`-Z` (`Gang_UtaraLuar`)**.
    - `Selatan1` `(144, -296)` & `Selatan2` `(-144, -296)`: faced `+Z` (`Gang_SelatanLuar`), gates moved from `+X`/`-X` to **`+Z` (`Gang_SelatanLuar`)**.
    - `Utara3` `(-214, 296)` & `Selatan3` `(-214, -296)`: retained `-Z` / `+Z` street alignment.
- **Fix Applied:**
  - Rebuilt via **`buildRumahKayuLimasanR15`** with `9.8`-stud timber walls, `PintuUtama` **`3.6 × 7.15` studs** (`KusenPintu` `4.16 × 7.51`), front & side lattice windows, house plaque, porch bench, bamboo birdcage, and `minY = 0.01`.

### G. `RumahBetawi_*` — 6 Modern Betawi Carport & Orange Water Tower Houses
- **Visual & Telemetry Evidence (`cat1_rumah_limasan_betawi.png`, `cat1_rumah_cs_mawar2.png`, `cat1_gang_panorama_warga.png`):**
  - **Door Height & False Door Name:** `PintuRumah` measured **`6.60 × 3.20` studs** (`< 6.80`), and `ACOutdoor` (`1.60` studs) matched `"door"` in telemetry.
  - **Double Conflicting Fence:** `buildRumahBetawiModern` built an internal front fence (`z = -11.4`) inside `PolishingGangWarga`'s outer perimeter fence (`cat1_rumah_limasan_betawi.png` left).
  - **Orientation, Road Encroachment & Tree Clip:**
    - `RumahBetawi_SawahUtara` `(208, 286)`: `yaw = -90` aimed `-Z` local toward **`+X` (into the river!)** while its yard gate sat on `-Z` (`cat1_rumah_limasan_betawi.png` left). Rotated to **`yaw = +90` (`-X`, facing `Gg. Sawah`)** with `-X` gate & culvert across `SelokanSawah_E_3`!
    - `RumahBetawi_SawahSelatan` `(208, -138)`: `yaw = -90` faced **`+X` (river)** AND its southern edge `z1 = -152` **encroached `2.0` studs onto `Gg. Mawar` (`Z = -150`)**! Shifted center to **`(208, -134)`** (`z1 = -146.3`, `3.7` studs clear of `Gg. Mawar`) and rotated to **`yaw = +90` (`-X`, facing `Gg. Sawah`)** with `-X` gate & culvert.
    - `RumahBetawi_UtaraLuarE` `(38, 314)`: `yaw = -90` faced `+X` into a coconut palm `(42, 326)` instead of **`-X` (`JalanRaya_NS`, `X = 16`)**. Rotated to **`yaw = +90` (`-X`, facing `JalanRaya_NS`)** and nudged the encroaching palm outside the roof overhang.
    - `MawarDepan` `(112, -88)`, `CempakaDepan` `(-62, -96)`, `CempakaMid` `(-118, -90)`: retained `+Z` (`JalanRaya_Selatan`) orientation; added 2 framed rear windows so their back walls visible from `Gg. Mawar` / `Gg. Cempaka` look warm and lived-in rather than blank white slabs.
- **Fix Applied:**
  - Rebuilt via **`buildRumahBetawiModernR15`** (`24.6 × 15.8 × 19.6` studs, `0` redundant internal fence, `UnitAC_Luar` rename, `PintuRumah` **`3.4 × 7.15` studs**, Betawi `LisplangGigiBalang` trim, carport, rear orange `TorenAirOranye`, front/side/rear windows, `minY = 0.01`).

---

## 3. Complete 42-House Orientation & Metrics Schedule (Post-Fix)

| # | Instance Name | Archetype | Center `(X, Z)` | Street / Gang Faced | `frontDir` | Door `W × H` (studs) | Target `minY` |
|---|---|---|---|---|---|---|---|
| 1 | `RumahCS_Masjid_1` | Serambi Batu R15 (Type 1) | `(-132, 187.5)` | `Gg. Masjid` (`Z=160`) | `-Z` | `3.40 × 7.15` | `0.01` |
| 2 | `RumahCS_Sawah_1` | Serambi Batu R15 (Type 1) | `(208, 18)` | `Gg. Sawah` (`X=177`) | `-X` | `3.40 × 7.15` | `0.01` |
| 3 | `RumahCS_Mawar_1` | Serambi Batu R15 (Type 1) | `(132, -188)` | `Gg. Mawar` (`Z=-160`) | `+Z` | `3.40 × 7.15` | `0.01` |
| 4 | `RumahCS_Kenanga_1` | Pelana Beranda R15 (Type 2) | `(132, 188)` | `Gg. Kenanga` (`Z=160`) | `-Z` | `3.50 × 7.15` | `0.01` |
| 5 | `RumahCS_Sawah_2` | Pelana Beranda R15 (Type 2) | `(208, -18)` | `Gg. Sawah` (`X=177`) | `-X` | `3.50 × 7.15` | `0.01` |
| 6 | `RumahCS_Cempaka_1` | Pelana Beranda R15 (Type 2) | `(-132, -188)` | `Gg. Cempaka` (`Z=-160`) | `+Z` | `3.50 × 7.15` | `0.01` |
| 7 | `RumahCS_Mawar_2` | Perumahan Kuning R15 (Type 3) | `(112, -124)` | `Gg. Mawar` (`Z=-150`) | `-Z` | `3.40 × 7.15` | `0.01` |
| 8 | `RumahCS_Cempaka_2` | Perumahan Kuning R15 (Type 3) | `(-112, -124)` | `Gg. Cempaka` (`Z=-150`) | `-Z` | `3.40 × 7.15` | `0.01` |
| 9 | `RumahTingkat_UtaraBarat1` | Rumah Tingkat 2L | `(-42, 240)` | `Gang_UtaraLuar` (`Z=260`) | `+Z` | `3.10 × 7.05` (Balkon `6.95`) | `0.01` |
| 10 | `RumahTingkat_UtaraBarat2` | Rumah Tingkat 2L | `(-126, 240)` | `Gang_UtaraLuar` (`Z=260`) | `+Z` | `3.10 × 7.05` (Balkon `6.95`) | `0.01` |
| 11 | `RumahTingkat_UtaraTimur1` | Rumah Tingkat 2L | `(44, 240)` | `Gang_UtaraLuar` (`Z=260`) | `+Z` | `3.10 × 7.05` (Balkon `6.95`) | `0.01` |
| 12 | `RumahTingkat_UtaraTimur2` | Rumah Tingkat 2L | `(132, 240)` | `Gang_UtaraLuar` (`Z=260`) | `+Z` | `3.10 × 7.05` (Balkon `6.95`) | `0.01` |
| 13 | `RumahTingkat_KenangaTimur` | Rumah Tingkat 2L | `(208, 186)` | `Gg. Kenanga` (`Z=160`) | `-Z` | `3.10 × 7.05` (Balkon `6.95`) | `0.01` |
| 14 | `RumahTingkat_SawahSelatan` | Rumah Tingkat 2L | `(208, -88)` | `Gg. Sawah` (`X=177`) | `-X` | `3.10 × 7.05` (Balkon `6.95`) | `0.01` |
| 15 | `RumahTingkat_MawarLuar1` | Rumah Tingkat 2L | `(44, -240)` | `Gang_SelatanLuar` (`Z=-260`) | `-Z` | `3.10 × 7.05` (Balkon `6.95`) | `0.01` |
| 16 | `RumahTingkat_MawarLuar2` | Rumah Tingkat 2L | `(132, -240)` | `Gang_SelatanLuar` (`Z=-260`) | `-Z` | `3.10 × 7.05` (Balkon `6.95`) | `0.01` |
| 17 | `RumahTingkat_CempakaLuar1` | Rumah Tingkat 2L | `(-44, -240)` | `Gang_SelatanLuar` (`Z=-260`) | `-Z` | `3.10 × 7.05` (Balkon `6.95`) | `0.01` |
| 18 | `RumahTingkat_CempakaLuar2` | Rumah Tingkat 2L | `(-132, -240)` | `Gang_SelatanLuar` (`Z=-260`) | `-Z` | `3.10 × 7.05` (Balkon `6.95`) | `0.01` |
| 19 | `RumahTingkat_BaratUtara` | Rumah Tingkat 2L | `(-318, 188)` | `Gang_BaratLuar` (`X=-290`) | `+X` | `3.10 × 7.05` (Balkon `6.95`) | `0.01` |
| 20 | `RumahTingkat_BaratSelatan` | Rumah Tingkat 2L | `(-318, -188)` | `Gang_BaratLuar` (`X=-290`) | `+X` | `3.10 × 7.05` (Balkon `6.95`) | `0.01` |
| 21 | `Kontrakan3Pintu_Utara1` | Kontrakan 3 Pintu | `(-84, 294)` | `Gang_UtaraLuar` (`Z=270`) | `-Z` | `3 × (3.00 × 7.05)` | `0.01` |
| 22 | `Kontrakan3Pintu_Utara2` | Kontrakan 3 Pintu | `(84, 294)` | `Gang_UtaraLuar` (`Z=270`) | `-Z` | `3 × (3.00 × 7.05)` | `0.01` |
| 23 | `Kontrakan3Pintu_Selatan1` | Kontrakan 3 Pintu | `(84, -294)` | `Gang_SelatanLuar` (`Z=-270`) | `+Z` | `3 × (3.00 × 7.05)` | `0.01` |
| 24 | `Kontrakan3Pintu_Selatan2` | Kontrakan 3 Pintu | `(-84, -294)` | `Gang_SelatanLuar` (`Z=-270`) | `+Z` | `3 × (3.00 × 7.05)` | `0.01` |
| 25 | `Kontrakan3Pintu_SawahN` | Kontrakan 3 Pintu | `(208, 232)` | `Gg. Sawah` (`X=177`) | `-X` | `3 × (3.00 × 7.05)` | `0.01` |
| 26 | `Kontrakan3Pintu_SawahS` | Kontrakan 3 Pintu | `(208, -232)` | `Gg. Sawah` (`X=177`) | `-X` | `3 × (3.00 × 7.05)` | `0.01` |
| 27 | `Kontrakan3Pintu_Barat1` | Kontrakan 3 Pintu | `(-322, 108)` | `Gang_BaratLuar` (`X=-290`) | `+X` | `3 × (3.00 × 7.05)` | `0.01` |
| 28 | `Kontrakan3Pintu_Barat2` | Kontrakan 3 Pintu | `(-322, -108)` | `Gang_BaratLuar` (`X=-290`) | `+X` | `3 × (3.00 × 7.05)` | `0.01` |
| 29 | `RumahLimasan_Utara1` | Kayu Limasan Jawa R15 | `(-144, 296)` | `Gang_UtaraLuar` (`Z=270`) | `-Z` | `3.60 × 7.15` | `0.01` |
| 30 | `RumahLimasan_Utara2` | Kayu Limasan Jawa R15 | `(144, 296)` | `Gang_UtaraLuar` (`Z=270`) | `-Z` | `3.60 × 7.15` | `0.01` |
| 31 | `RumahLimasan_Utara3` | Kayu Limasan Jawa R15 | `(-214, 296)` | `Gang_UtaraLuar` (`Z=270`) | `-Z` | `3.60 × 7.15` | `0.01` |
| 32 | `RumahLimasan_Selatan1` | Kayu Limasan Jawa R15 | `(144, -296)` | `Gang_SelatanLuar` (`Z=-270`) | `+Z` | `3.60 × 7.15` | `0.01` |
| 33 | `RumahLimasan_Selatan2` | Kayu Limasan Jawa R15 | `(-144, -296)` | `Gang_SelatanLuar` (`Z=-270`) | `+Z` | `3.60 × 7.15` | `0.01` |
| 34 | `RumahLimasan_Selatan3` | Kayu Limasan Jawa R15 | `(-214, -296)` | `Gang_SelatanLuar` (`Z=-270`) | `+Z` | `3.60 × 7.15` | `0.01` |
| 35 | `RumahLimasan_BaratTgh` | Kayu Limasan Jawa R15 | `(-322, 16)` | `Gang_BaratLuar` (`X=-290`) | `+X` | `3.60 × 7.15` | `0.01` |
| 36 | `RumahLimasan_BaratSel` | Kayu Limasan Jawa R15 | `(-322, -22)` | `Gang_BaratLuar` (`X=-290`) | `+X` | `3.60 × 7.15` | `0.01` |
| 37 | `RumahBetawi_MawarDepan` | Betawi Modern R15 | `(112, -88)` | `JalanRaya_Selatan` (`Z=-66`) | `+Z` | `3.40 × 7.15` | `0.01` |
| 38 | `RumahBetawi_CempakaDepan` | Betawi Modern R15 | `(-62, -96)` | `JalanRaya_Selatan` (`Z=-66`) | `+Z` | `3.40 × 7.15` | `0.01` |
| 39 | `RumahBetawi_CempakaMid` | Betawi Modern R15 | `(-118, -90)` | `JalanRaya_Selatan` (`Z=-66`) | `+Z` | `3.40 × 7.15` | `0.01` |
| 40 | `RumahBetawi_SawahUtara` | Betawi Modern R15 | `(208, 286)` | `Gg. Sawah` (`X=177`) | `-X` | `3.40 × 7.15` | `0.01` |
| 41 | `RumahBetawi_SawahSelatan` | Betawi Modern R15 | `(208, -134)` | `Gg. Sawah` (`X=177`) | `-X` | `3.40 × 7.15` | `0.01` |
| 42 | `RumahBetawi_UtaraLuarE` | Betawi Modern R15 | `(38, 314)` | `JalanRaya_NS` (`X=16`) | `-X` | `3.40 × 7.15` | `0.01` |

---

## 4. Guardrails, Idempotency & Cross-Category Compatibility
- **Idempotent Execution:** Running `tools/prepublish_audit/fix_01_houses_and_yards.luau` 1× or N× in Studio Edit mode produces the exact same 42 house models, `0.01` ground seating, door dimensions, tree clearances, and `PolishingGangWarga` hierarchy.
- **Cross-Script Harmony:** Verified non-interfering with `fix_02_gapura_signs_props.luau` (`PropertiHidup` clotheslines enclosed cleanly inside yards; front planters inset to `z_local = 3.2` so `KucingKampung_8/9/11` at `Z = ±162.4` rest on open cobblestone), `fix_03_lively_interiors.luau` (`HidupkanBangunan`), and `fix_04_plots_and_gangs.luau` (`Plots` & `PortalGang_*`).
- **Project Guardrails:** `0` scripts (`LuaSourceContainer` stripped), `0` real-world brands or Akhir Pekan IP, `PointLight.Brightness <= 0.28` (`<= 0.45`), `AutoLocalize = false` on all `SurfaceGui` labels, `Anchored = true` on all parts, `CanCollide = false` & `CanQuery = false` on small decorative props, and `src/` untouched.
