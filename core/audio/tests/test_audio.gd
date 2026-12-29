extends TestKit
## Every Sfx event name must resolve to an imported OGG AudioStream, and the
## pooled AudioDirector must load all of them.

func test_every_sfx_name_has_an_ogg_clip() -> void:
	for event_name in Sfx.ALL:
		var path := ""
		for folder in Sfx.CLIP_DIRS:
			var candidate := "%s/%s.ogg" % [folder, String(event_name)]
			if ResourceLoader.exists(candidate):
				path = candidate
				break
		assert_true(not path.is_empty(), "missing OGG clip for %s" % String(event_name))
		if path.is_empty():
			continue
		var stream := load(path) as AudioStream
		assert_true(stream != null, "clip for %s does not load as AudioStream" % String(event_name))


func test_audio_director_loads_every_event() -> void:
	var director := AudioDirector.new()
	track(director)
	for event_name in Sfx.ALL:
		assert_true(director.has_event(event_name), "AudioDirector did not load %s" % String(event_name))
