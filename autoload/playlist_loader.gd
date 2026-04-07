extends Node
## Loads all tracks into MusicManager's playlist.
## Uses explicit file list so it works in exported builds (DirAccess can't scan .pck files).

const ALBUM_PATH := "res://music/verti & rains' trek through the hexd landscape/"
const ALBUM_NAME := "verti & rains' trek through the hexd landscape"
const ARTIST := "Vertigoaway, rainsdeaf"
const COVER_FILE := "Cover of verti & rains' trek through the hexd landscape by Vertigoaway, rainsdeaf.jpg"

const TRACKS := [
	"DIED.ogg",
	"IN EFFEVT.ogg",
	"JUNGLEE SPIIT.ogg",
	"TAPECEPTION.ogg",
	"WHAT THA FUCK IS HAPPENININ HEEERE.ogg",
	"a lofty end.ogg",
	"aftermath.ogg",
	"chaotic aberration.ogg",
	"crashed.ogg",
	"d8imension hole.ogg",
	"donkage.ogg",
	"fragment of a dunjeon.ogg",
	"fuck assdifi.ogg",
	"hexd landscape itself beats harder than a bleeding synth.ogg",
	"i never fukd a bih w a prolap.ogg",
	"kivkin it.ogg",
	"lake of shadows-dry spell.ogg",
	"papa hates me.ogg",
	"pls take ur shoes off b4 entering.ogg",
	"ritual rave.ogg",
	"smomked out.ogg",
	"stuck-seasick.ogg",
	"trains a coming.ogg",
	"trains not making it.ogg",
	"wandering.ogg",
]


func _ready() -> void:
	await get_tree().process_frame
	_load_tracks()


func _load_tracks() -> void:
	var cover_art : Texture2D = null
	var cover_path := ALBUM_PATH + COVER_FILE
	if ResourceLoader.exists(cover_path):
		cover_art = load(cover_path) as Texture2D

	for file_name: String in TRACKS:
		var path : String = ALBUM_PATH + file_name
		if not ResourceLoader.exists(path):
			push_warning("PlaylistLoader: Track not found: %s" % path)
			continue
		var stream := load(path) as AudioStream
		if stream:
			var track := TrackMetadata.new()
			track.title = file_name.get_basename()
			track.artist = ARTIST
			track.album = ALBUM_NAME
			track.stream = stream
			track.cover_art = cover_art
			MusicManager.playlist.append(track)

	print("[PlaylistLoader] Loaded %d tracks" % MusicManager.playlist.size())
