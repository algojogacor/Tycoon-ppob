--!strict
-- Seats.luau
-- Konfigurasi terpusat kursi & bangku universal kampung (tinggi permukaan duduk,
-- orientasi & offset per jenis furnitur, jarak eksklusi warga/halangan kaki, dan spesifikasi bangku Musholla).

export type SeatKind =
	"cashier"
	| "waiting"
	| "ronda"
	| "park"
	| "warung"
	| "halte"
	| "musholla"
	| "terrace"
	| "interior"

export type MushollaBenchSpec = {
	name: string,
	position: Vector3,
	lookDir: Vector3,
	label: string,
}

local Seats = {
	TagName = "KampungSeat",
	CashierTagName = "KampungCashierSeat",
	GeneratedFolderName = "KampungSeats",

	-- Ukuran Part Seat transparan di server (permukaan atas = Position.Y + Size.Y * 0.5).
	SeatPartSize = Vector3.new(1.75, 0.24, 1.75),
	CashierSeatSize = Vector3.new(2.0, 0.24, 2.0),

	-- Jarak prompt lokal & toleransi validasi server.
	PromptRadius = 6.8,
	ServerMaxSitDist = 10.8,
	CashierMaxSitDist = 9.8,
	RateLimitSec = 0.18,

	-- Ukuran sel Spatial Hash Grid 2D di klien (O(1) lookup untuk ~250 Seat).
	SpatialCellSize = 16.0,

	-- Radius eksklusi agar Seat pemain bebas bentrok bahu/lengan dengan warga statis (>= 2.5 stud) & prop bawaannya.
	NpcExclusionRadiusXZ = 2.55,
	StandingNpcExclusionRadiusXZ = 1.95,
	NpcPropExclusionRadiusXZ = 1.60,
	NpcExclusionHeightY = 3.4,
	MinSeatSpacingXZ = 1.85,

	-- Offset vertikal panggul R15 di atas permukaan atas dudukan fisik:
	-- dikalibrasi terhadap ketebalan paha R15 blocky/boy pada animasi duduk 2506281703
	-- agar paha menempel tepat di atas bilah papan dudukan dan sepatu tidak amblas ke tanah.
	DefaultHipAboveSurface = 1.46,
	CashierHipAboveSeatCenter = 1.35,

	-- Offset geometri spesifik per jenis furnitur:
	ParkBenchFrontOffset = 0.54, -- Geser maju dari bidang sandaran Meshes/BENH ke tengah bilah dudukan datar
	ParkBenchMeshSeatFromBottom = 1.62, -- Fallback tinggi bilah dudukan Meshes/BENH bila raycast mesh mengenai Box hull
	PlasticChairMeshSeatFromBottom = 1.46, -- KursiKasir / KursiTunggu mesh
	TerraceChairPullback = 0.20, -- Titik duduk sedikit mundur di atas KursiTeras yang sudah ditarik fisik menjauhi meja
	TerraceChairShiftOptions = { 0.46, 0.34, 0.22 }, -- Jarak tarik fisik KursiTeras menjauhi MejaKursiTeras (dicoba dari terbesar)
	DeckEdgeLipInset = 0.38, -- Jarak dari bibir luar panggung Pos Ronda / Gazebo agar kaki menjuntai bebas di luar panggung

	-- Offset keluar saat berdiri (melangkah ke arah bebas meja/sandaran).
	StandForwardStep = 1.20,

	-- Dua Bangku Kayu Serambi Musholla Al-Ikhlas (dibangun prosedural saat server start,
	-- bebas dari jalur Ustadz Hasyim (-216.5, 194), pasangan ngobrol (-204, 192..195.2),
	-- GentongAirMusholla (-214, 206), dan Taman Wudhu (-210, 213)).
	MushollaBenches = {
		{
			name = "BangkuMusholla_SerambiWudhu",
			position = Vector3.new(-209.6, 0.32, 203.2),
			lookDir = Vector3.new(0, 0, -1),
			label = "Bangku Musholla",
		},
		{
			name = "BangkuMusholla_SerambiTimur",
			position = Vector3.new(-216.2, 0.32, 184.4),
			lookDir = Vector3.new(1, 0, 0),
			label = "Bangku Musholla",
		},
	} :: { MushollaBenchSpec },
}

return table.freeze(Seats)
