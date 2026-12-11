class_name SpineBakerScreen extends Node

@export_multiline var json_text: String
@export_multiline var atlas_text: String
@export var dir: String

var parser := SpineParser.new()

func _ready() -> void:
	var data := parser.parse(json_text, atlas_text, dir)
	var temp: Dictionary[SPBone, Node2D] = {}
		
	for bone_data in data.bones.values():
		var box := Node2D.new()
		# box.position = Vector2(bone_data.pos.x, -bone_data.pos.y)
		# box.rotation_degrees = -bone_data.rotation
		# box.scale = bone_data.scale
		box.name = bone_data.name
		temp[bone_data] = box

	var root: Node2D = null
	
	for bone_data in temp:
		var bone2d: Node2D = temp[bone_data]
		if bone_data.parent == null:
			root = bone2d
		else:
			temp[bone_data.parent].add_child(bone2d)


	for slot_name in data.slots:
		var slot: SPSlot = data.slots[slot_name]
		if slot.attachment.is_empty():
			continue

		var region: SPRegion = data.atlas.regions.get(slot.attachment)
		if region == null:
			continue

		var spr := Sprite2D.new()
		spr.name = slot_name
		spr.texture = ImageTexture.create_from_image(region.image)
		temp[slot.bone].add_child(spr)

	add_child(root)
	root.print_tree()

	
	var animation: SPAnimation = data.animations["bulletAni"]
	var timeline: SPTimeline = animation.timelines[0]
	var sprite: Sprite2D = root.find_child(timeline.slot, true, false)

	var skin: Dictionary = data.skins.default[timeline.slot]
	var bbox := Rect2()
	var first := true
	var padding := 2
	
	for key in timeline.keys:
		var region_name: String = key["name"]
		var region: SPRegion = data.atlas.regions[region_name]
		var attachment: Dictionary = skin[region_name]
		var size := Vector2(attachment.width + padding, attachment.height + padding)
		var center := Vector2(attachment.x, -attachment.y)
		var rect := Rect2(center - size / 2.0, size)
		bbox = rect if first else bbox.merge(rect)
		first = false
		sprite.texture = ImageTexture.create_from_image(region.image)
		sprite.position = Vector2(float(attachment.x), -float(attachment.y))

	var ct: PanelContainer = $PanelContainer
	ct.size = bbox.size
	ct.position = bbox.position

	for i in 3:
		for key in timeline.keys:
			var region_name: String = key["name"]
			var att: Dictionary = skin[region_name]
			sprite.texture = ImageTexture.create_from_image(data.atlas.regions[region_name].image)
			sprite.position = Vector2(float(att.x), -float(att.y))
			await get_tree().create_timer(0.1).timeout
			
