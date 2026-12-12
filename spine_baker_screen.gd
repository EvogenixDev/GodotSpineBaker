@tool
class_name SpineBakerScreen extends Node

class BakeResult:
	var sheet: Image
	var columns: int
	var rows: int

@export_file_path("*.json") var json_path: String
@export_tool_button("Bake") var bake := _bake

var parser := SpineParser.new()

func _bake() -> void:
	var json_text := FileAccess.get_file_as_string(json_path)
	var atlas_text := FileAccess.get_file_as_string(json_path.replace(".json", ".atlas.txt"))
	var data := parser.parse(json_text, atlas_text, json_path.get_base_dir())
	var result := await _bake_animation(data.animations["bulletAni"], data)
	result.sheet.save_png("res://out.png")
	EditorInterface.get_resource_filesystem().scan()
	

func _bake_animation(animation: SPAnimation, data: SPData) -> BakeResult:
	var root := _create_view(data)
	var timeline: SPTimeline = animation.timelines[0]
	var sprite: Sprite2D = root.find_child(timeline.slot, true, false)

	var skin: Dictionary = data.skins.default[timeline.slot]
	var bbox := Rect2()
	var first := true
	var drawings: Array[Dictionary] = []
	
	for key in timeline.keys:
		var region_name: String = key["name"]
		var attachment: Dictionary = skin[region_name]
		var size := Vector2(attachment.width, attachment.height)
		var center := Vector2(attachment.x, -attachment.y)
		var rect := Rect2(center - size / 2.0, size)
		bbox = rect if first else bbox.merge(rect)
		first = false
		drawings.append({  
			"texture" = ImageTexture.create_from_image(data.atlas.regions[region_name].image),
			"offset" = Vector2(float(attachment.x), -float(attachment.y))
		})

	var viewport := SubViewport.new()
	viewport.size = Vector2i(bbox.size)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.add_child(root)
	add_child(viewport)

	var frame_size := Vector2i(bbox.size)
	var frame_count := drawings.size()
	var rows := 2
	var columns := ceili(float(frame_count) / rows)
	var sheet := Image.create_empty(columns * frame_size.x, rows * frame_size.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color.TRANSPARENT)

	for i in drawings.size():
		var drawing = drawings[i]
		sprite.position = drawing.offset - bbox.position
		sprite.texture = drawing.texture
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var stamp = viewport.get_texture().get_image()
		var dst := Vector2i((i % columns) * frame_size.x, (i / columns) * frame_size.y)
		var rect := Rect2i(Vector2i(0, 0), frame_size)
		sheet.blend_rect(stamp, rect, dst)

	viewport.queue_free()

	var result := BakeResult.new()
	result.sheet = sheet
	result.columns = columns
	result.rows = rows
	return result

	
func _create_view(data: SPData) -> Node2D:
	var temp: Dictionary[SPBone, Node2D] = {}
	
	for bone_data in data.bones.values():
		var box := Node2D.new()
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

	return root
