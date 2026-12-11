class_name CharacterLoadout
extends Resource
## Presentation-only variation of a base character model: colour tint, body
## scale and attached gear. Lets several units share one model and skeleton
## while reading as different characters. Gameplay never reads this.

@export var display_name: String = ""
## Multiplied into the model's albedo.
@export var tint: Color = Color.WHITE
## Non-uniform body scale (x = width, y = height, z = depth).
@export var body_scale: Vector3 = Vector3.ONE
@export var attachments: Array[CharacterAttachment] = []
