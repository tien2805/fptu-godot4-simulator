# File: res://scripts/story/PhonePages.gd
# The registry of the phone's pages (Wave 8 step 0, spec 2026-11-17-waves-8-9-master-design.md section 2.3), so every
# stream adds a tab from its own file and nobody edits StoryPhone.gd for it:
#   PhonePages.register("notebook", "Sổ tay", PhonePages.ORDER["notebook"], MischiefBook.build_page, "always")
#   # build_fn(list: VBoxContainer, phone: StoryPhone) fills the page; StoryPhone calls it from refresh()
#
# when: "always" (story and free roam), "story" (only while the phone serves the story), "free" (only outside it).
# StoryPhone registers its own four pages (Tin nhắn, Nhiệm vụ, Bằng chứng, Tủ đồ) the first time it is built; a page
# registered under one of those ids before that replaces the built-in one. Registering an id again replaces it.
# The final tab order (spec 2.3) is ORDER; the number keys [1] to [8] open the page whose order is that number.
# The registry is global and static (a page outlives any one phone): build_fn must not hold a phone or a world node,
# take what it needs from its `phone` argument (phone.roam, phone.director). A static function or a lambda written in a
# static function is safe; a lambda made inside a node's method dies with that node and is then skipped.
class_name PhonePages
extends RefCounted

const WHEN: Array[String] = ["always", "story", "free"]
## Page id -> its number (spec 2.3): the tab position and the number key.
const ORDER: Dictionary = {
	"messages": 1,    # Tin nhắn (story, built in)
	"today": 2,       # Hôm nay (story; Wave 9 stream week)
	"missions": 3,    # Nhiệm vụ (story, built in)
	"evidence": 4,    # Bằng chứng (story, built in)
	"side": 5,        # Việc phụ (always; Wave 8 stream world)
	"notebook": 6,    # Sổ tay (always; Wave 8 stream mischief)
	"wardrobe": 7,    # Tủ đồ (always, built in; grows in 12.4)
	"profile": 8,     # Hồ sơ (always; Wave 8 stream world)
}

## Bumped on every change: StoryPhone rebuilds its tab row when it moved.
static var revision: int = 0
static var _pages: Dictionary = {}   # id -> {"id", "title", "order", "build", "when"}


static func register(id: String, title: String, order: int, build_fn: Callable, when: String = "always") -> void:
	if id == "":
		return
	if not (when in WHEN):
		push_warning("PhonePages: unknown 'when' %s for %s (use always / story / free)" % [when, id])
		when = "always"
	_pages[id] = {"id": id, "title": title, "order": order, "build": build_fn, "when": when}
	revision += 1


static func unregister(id: String) -> void:
	if _pages.erase(id):
		revision += 1


static func has_page(id: String) -> bool:
	return _pages.has(id)


## The page's entry ({} when there is none).
static func page(id: String) -> Dictionary:
	return _pages.get(id, {})


## true when the page shows on a phone that serves the story (story = true) or free roam (story = false).
static func shown(p: Dictionary, story: bool) -> bool:
	var w: String = String(p.get("when", "always"))
	return w == "always" or (w == "story") == story


## The pages shown in that mode, by order (then id); a page whose build function died is left out.
static func pages(story: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Variant in _pages.values():
		var d: Dictionary = p
		if shown(d, story) and (d["build"] as Callable).is_valid():
			out.append(d)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["order"]) < int(b["order"]) or (int(a["order"]) == int(b["order"]) and String(a["id"]) < String(b["id"])))
	return out


## Tests: forget every page (StoryPhone registers its built-in ones again when it is next built or refreshed).
static func reset() -> void:
	_pages.clear()
	revision += 1
