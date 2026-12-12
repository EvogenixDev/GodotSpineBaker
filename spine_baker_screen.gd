@tool
class_name SpineBakerScreen extends Node

class BakeResult:
	var sheet: Image
	var columns: int
	var rows: int
	var error: String

	static func with_error(err: String) -> BakeResult:
		var r := BakeResult.new()
		r.error = err
		return r

## Путь к основному файлу из спайна
@export_file("*.json") var json_path: String
## Опционально - расширение файла с атласом.
## используется .txt, чтобы видеть файл в движке
@export var atlas_extension: String = ".atlas.txt"
## Имя анимации, которую нужно запечь
@export var animation_name: String
## Количество строк в выходном спрайт листе
@export var rows_count: int = 2
@export_tool_button("Bake") var bake := _bake

var parser := SpineParser.new()

func _bake() -> void:
	var json_text := FileAccess.get_file_as_string(json_path)
	var atlas_text := FileAccess.get_file_as_string(json_path.replace(".json", atlas_extension))
	
	var data := parser.parse(json_text, atlas_text, json_path.get_base_dir())
	var result := await _bake_animation(data.animations[animation_name], data)
	
	if result.error:
		print("Ошибка парсинга: ", result.error)
		return

	result.sheet.save_png("res://_output/%s" % json_path.get_file().replace(".json", ".png"))
	EditorInterface.get_resource_filesystem().scan()


## Запечка анимации в спрайт лист
func _bake_animation(animation: SPAnimation, data: SPData) -> BakeResult:
	#TODO: работает некорректно. Парсер анимации нужно будет исправить
	if animation.timelines.size() > 1:
		return BakeResult.with_error("Нельзя больше одной дорожки анимации")

	if animation.timelines[0].type != "slots":
		return BakeResult.with_error("Допустима только покадровая анимация")
		
	var root := _create_view(data)
	var timeline: SPTimeline = animation.timelines[0]
	var sprite: Sprite2D = root.find_child(timeline.slot, true, false)

	var skin: Dictionary = data.skins.default[timeline.slot]
	var bbox := Rect2()
	var first := true
	var drawings: Array[Dictionary] = []

	# Вычисление финальных размеров и позиции кадров
	for key in timeline.keys:
		var region_name: String = key["name"]
		var attachment: Dictionary = skin[region_name]
		var size := Vector2(attachment.width, attachment.height)
		var center := Vector2(attachment.get("x", 0.0), -attachment.get("y", 0.0))
		var rect := Rect2(center - size / 2.0, size)
		bbox = rect if first else bbox.merge(rect)
		first = false
		drawings.append({  
			"texture" = ImageTexture.create_from_image(data.atlas.regions[region_name].image),
			"offset" = center
		})

	var viewport := SubViewport.new()
	viewport.size = Vector2i(bbox.size)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.add_child(root)
	add_child(viewport)

	var frame_size := Vector2i(bbox.size)
	var frame_count := drawings.size()
	var rows := mini(rows_count, frame_count)
	var columns := ceili(float(frame_count) / rows)
	var sheet := Image.create_empty(columns * frame_size.x, rows * frame_size.y, false, Image.FORMAT_RGBA8)
	sheet.fill(Color.TRANSPARENT)

	# Финальный рендеринг каждого кадра на спрайт листе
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


## Создание структуры спрайтов для анимации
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
