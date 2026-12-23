class_name AITextures
extends RefCounted

## 风格验证版外挂贴图（仅限本轮甲方提供的 6 张 AI 生成素材，无版权问题）。
## 全部位于 res://assets/textures/，1024×1024 JPG；按 id 缓存加载。
## 若某张贴图缺失则返回 null，调用方 shader 会退回程序化细节。

const TEXTURE_DIR := "res://assets/textures/"
const FILES: Dictionary = {
	"bark": "bark_conifer.jpg",
	"ground_forest": "ground_forest.jpg",
	"rock_moss": "rock_moss.jpg",
	"leather_cloth": "leather_cloth.jpg",
	"grass_meadow": "grass_meadow.jpg",
	"ground_sand": "ground_sand.jpg",
}

static var _cache: Dictionary = {}


static func get_texture(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id] as Texture2D
	var file_name: String = String(FILES.get(id, ""))
	var tex: Texture2D = null
	if file_name != "":
		var path := TEXTURE_DIR + file_name
		if ResourceLoader.exists(path):
			tex = load(path) as Texture2D
	_cache[id] = tex
	return tex


static func has_texture(id: String) -> bool:
	return get_texture(id) != null
