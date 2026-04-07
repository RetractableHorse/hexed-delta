class_name TrackMetadata
extends Resource
## Metadata for a music track. Create .tres files in the editor to define tracks.

@export var title: String = ""
@export var artist: String = ""
@export var album: String = ""
@export var stream: AudioStream = null
@export var cover_art: Texture2D = null
