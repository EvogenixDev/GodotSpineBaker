class_name SpineParser

func parse(json_text: String, atlas_text: String, dir: String) -> SPData:
	var json: Dictionary = JSON.parse_string(json_text)
	var data := SPData.new()
	data.atlas      = _parse_atlas(atlas_text, dir)
	data.bones      = _parse_bones(json.get("bones", []))
	data.slots      = _parse_slots(json.get("slots", []), data.bones)
	data.animations = _parse_animations(json.get("animations", {}))
	data.skins      = json.get("skins", {})
	return data


func _parse_atlas(text: String, dir: String) -> SPAtlas:
	var regions: Dictionary[String, SPRegion] = {}
	var current_region: SPRegion = null
	var expect_page := true
	var current_page := ""
	
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.is_empty():
			expect_page = true
			current_region = null
			continue

		if ":" not in line:
			if expect_page:
				current_page = line
				expect_page = false
			else:
				current_region = SPRegion.new()
				current_region.name = line
				regions[line] = current_region

			continue

		if current_region == null:
			continue

		var param := line.split(":", true, 1)
		var key := param[0].strip_edges()
		var value := param[1].strip_edges()

		match key:
			"xy":     current_region.xy = _vec2i(value)
			"size":   current_region.size = _vec2i(value)
			"orig":   current_region.orig = _vec2i(value)
			"offset": current_region.offset = _vec2i(value)
			"rotate": current_region.rotate = value == "true"

	var atlas := SPAtlas.new()
	atlas.page = current_page
	atlas.regions = regions
	atlas.image = Image.load_from_file(dir.path_join(atlas.page))
	
	var max_w := 0
	var max_h := 0

	for region: SPRegion in regions.values():
		max_w = maxi(region.size.x, max_w)
		max_h = maxi(region.size.y, max_h)
		region.image = _extract_image(atlas.image, region)

	atlas.max_region_size = Vector2i(max_w, max_h)
	return atlas


func _extract_image(full: Image, region: SPRegion) -> Image:
	var size := Vector2i(region.size.y, region.size.x) if region.rotate else region.size
	var tex := full.get_region(Rect2i(region.xy, size))
	if region.rotate: tex.rotate_90(CLOCKWISE)
	tex.convert(Image.FORMAT_RGBA8)
	return tex


func _vec2i(t: String) -> Vector2i:
	var strs := t.split(",") as PackedStringArray
	return Vector2i(int(strs[0].strip_edges()), int(strs[1].strip_edges()))


func _parse_bones(array: Array) -> Dictionary[String, SPBone]:
	var bones: Dictionary[String, SPBone] = {}

	for b: Dictionary in array:
		var bone = SPBone.new()
		bone.pos = Vector2(b.get("x", 0), b.get("y", 0))
		bone.scale = Vector2(b.get("scaleX", 1.0), b.get("scaleY", 1.0))
		bone.parent = bones.get(b.get("parent", ""))
		bone.rotation = b.get("rotation", 0.0)
		bone.name = b.get("name")
		bones[bone.name] = bone

	return bones


func _parse_slots(array: Array, bones: Dictionary[String, SPBone]) -> Dictionary[String, SPSlot]:
	var slots: Dictionary[String, SPSlot] = {}

	for s: Dictionary in array:
		var slot := SPSlot.new()
		slot.name = s.get("name")
		slot.bone = bones.get(s.get("bone", ""))
		slot.attachment = s.get("attachment", "")
		slot.color = s.get("color", Color.WHITE)
		slots[slot.name] = slot

	return slots


func _parse_animations(dict: Dictionary) -> Dictionary[String, SPAnimation]:
	var result: Dictionary[String, SPAnimation] = {}
	
	for anim_name in dict.keys():
		var anim := SPAnimation.new()
		anim.name = anim_name
		
		var raw: Dictionary = dict[anim_name]
		var max_t: float = 0.0

		for slot_name in raw.get("slots", {}):
			var tracks: Dictionary = raw.slots[slot_name]
			for track_type in tracks:
				var tl := SPTimeline.new()
				tl.type = track_type
				tl.slot = slot_name
						
				var typed_keys: Array[Dictionary] = []
				typed_keys.assign(tracks[track_type])
				tl.keys = typed_keys
						
				for key in tl.keys:
					max_t = maxf(max_t, float(key.get("time", 0.0)))
											
				anim.timelines.append(tl)

		anim.duration = max_t
		result[anim.name] = anim
		
	return result
