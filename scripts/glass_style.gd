extends RefCounted

static var _button_styles: Dictionary = {}
static var _background: GradientTexture2D
static var _radial_glow: ImageTexture


static func button_style(variant: String) -> StyleBoxTexture:
	if _button_styles.has(variant):
		return _button_styles[variant] as StyleBoxTexture

	var top := Color(0.34, 0.52, 0.7, 0.56)
	var bottom := Color(0.11, 0.19, 0.31, 0.46)
	var border := Color(0.72, 0.9, 1.0, 0.36)
	match variant:
		"hover":
			top = Color(0.48, 0.72, 0.9, 0.66)
			bottom = Color(0.16, 0.32, 0.52, 0.56)
			border = Color(0.82, 0.95, 1.0, 0.58)
		"pressed":
			top = Color(0.18, 0.34, 0.5, 0.62)
			bottom = Color(0.08, 0.14, 0.24, 0.58)
			border = Color(0.54, 0.8, 0.94, 0.45)
		"disabled":
			top = Color(0.34, 0.39, 0.46, 0.36)
			bottom = Color(0.17, 0.2, 0.26, 0.32)
			border = Color(0.68, 0.74, 0.8, 0.24)
		"accent":
			top = Color(0.27, 0.9, 0.78, 0.78)
			bottom = Color(0.12, 0.46, 0.69, 0.72)
			border = Color(0.72, 1.0, 0.96, 0.64)
		"accent_hover":
			top = Color(0.5, 1.0, 0.87, 0.84)
			bottom = Color(0.19, 0.61, 0.84, 0.78)
			border = Color(0.88, 1.0, 1.0, 0.78)
		"accent_pressed":
			top = Color(0.18, 0.66, 0.63, 0.76)
			bottom = Color(0.08, 0.32, 0.53, 0.72)
			border = Color(0.55, 0.92, 0.9, 0.62)
		"hud":
			top = Color(0.19, 0.35, 0.54, 0.58)
			bottom = Color(0.04, 0.08, 0.15, 0.52)
			border = Color(0.62, 0.83, 1.0, 0.3)
		"panel":
			top = Color(0.2, 0.34, 0.54, 0.48)
			bottom = Color(0.05, 0.1, 0.2, 0.42)
			border = Color(0.68, 0.86, 1.0, 0.28)

	var image := Image.create(96, 64, false, Image.FORMAT_RGBA8)
	var corner_radius := 20.0
	for y in image.get_height():
		for x in image.get_width():
			var edge_x := minf(float(x), float(image.get_width() - 1 - x))
			var edge_y := minf(float(y), float(image.get_height() - 1 - y))
			if edge_x < corner_radius and edge_y < corner_radius:
				var dx := corner_radius - edge_x
				var dy := corner_radius - edge_y
				if dx * dx + dy * dy > corner_radius * corner_radius:
					image.set_pixel(x, y, Color.TRANSPARENT)
					continue

			var amount := float(y) / float(image.get_height() - 1)
			var color := top.lerp(bottom, amount)
			if y < 18:
				var gloss := 0.1 * (1.0 - float(y) / 18.0)
				color = color.lerp(color.lightened(0.65), gloss)
			if y == 2:
				color = border
			elif y < 2 or x < 2 or x >= image.get_width() - 2 or y >= image.get_height() - 2:
				color = border.darkened(0.16) if y >= image.get_height() - 2 else border
			image.set_pixel(x, y, color)

	var texture := ImageTexture.create_from_image(image)
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.texture_margin_left = corner_radius
	style.texture_margin_right = corner_radius
	style.texture_margin_top = corner_radius
	style.texture_margin_bottom = corner_radius
	style.content_margin_left = 20.0
	style.content_margin_right = 20.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	style.draw_center = true
	_button_styles[variant] = style
	return style


static func background_texture() -> GradientTexture2D:
	if _background != null:
		return _background
	var gradient := Gradient.new()
	gradient.set_color(0, Color("19384f"))
	gradient.add_point(0.32, Color("182944"))
	gradient.add_point(0.72, Color("111d35"))
	gradient.set_color(gradient.get_point_count() - 1, Color("080d17"))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 2
	texture.height = 256
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	_background = texture
	return _background


static func radial_glow_texture() -> ImageTexture:
	if _radial_glow != null:
		return _radial_glow
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var center := Vector2(63.5, 63.5)
	for y in image.get_height():
		for x in image.get_width():
			var distance := Vector2(float(x), float(y)).distance_to(center) / 64.0
			var alpha := pow(maxf(0.0, 1.0 - distance), 2.0) * 0.48
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	_radial_glow = ImageTexture.create_from_image(image)
	return _radial_glow
