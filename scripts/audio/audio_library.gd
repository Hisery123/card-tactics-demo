class_name AudioLibrary
extends Resource
## Maps cue ids to audio streams. Game code only ever names a cue id, so a
## sound can be replaced by pointing its id at a different file.

@export var music: Dictionary = {}
@export var ambience: Dictionary = {}
@export var sfx: Dictionary = {}
