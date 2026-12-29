extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	print("=== Biblioteca Headless Test Runner ===")

	var repo_suite: TestCatalogRepository = TestCatalogRepository.new()
	_run_suite("TestCatalogRepository", repo_suite.get_tests())

	var query_suite: TestShelfQuery = TestShelfQuery.new()
	_run_suite("TestShelfQuery", query_suite.get_tests())

	var editor_suite: TestCatalogEditor = TestCatalogEditor.new()
	_run_suite("TestCatalogEditor", editor_suite.get_tests())

	var media_suite: TestMediaLoader = TestMediaLoader.new()
	_run_suite("TestMediaLoader", media_suite.get_tests())

	var adapters_suite: TestAdapters = TestAdapters.new()
	_run_suite("TestAdapters", adapters_suite.get_tests())

	var sidecar_suite: TestSidecarAdapter = TestSidecarAdapter.new()
	_run_suite("TestSidecarAdapter", sidecar_suite.get_tests())

	var preview_suite: TestBookPreview = TestBookPreview.new()
	_run_suite("TestBookPreview", preview_suite.get_tests())

	var walk_suite: TestWalkController = TestWalkController.new()
	_run_suite("TestWalkController", walk_suite.get_tests())

	var atmosphere_suite: TestAtmosphereScheduler = TestAtmosphereScheduler.new()
	_run_suite("TestAtmosphereScheduler", atmosphere_suite.get_tests())

	var book_anim_suite: TestBookAnimationState = TestBookAnimationState.new()
	_run_suite("TestBookAnimationState", book_anim_suite.get_tests())

	var grouping_suite: TestShelfBookGrouping = TestShelfBookGrouping.new()
	_run_suite("TestShelfBookGrouping", grouping_suite.get_tests())

	var folder_shelf_suite: TestFolderShelfImport = TestFolderShelfImport.new()
	_run_suite("TestFolderShelfImport", folder_shelf_suite.get_tests())

	var row_layout_suite: TestShelfRowLayout = TestShelfRowLayout.new()
	_run_suite("TestShelfRowLayout", row_layout_suite.get_tests())

	var chapter_tree_suite: TestBookChapterTree = TestBookChapterTree.new()
	_run_suite("TestBookChapterTree", chapter_tree_suite.get_tests())

	var postit_suite: TestPostitQuery = TestPostitQuery.new()
	_run_suite("TestPostitQuery", postit_suite.get_tests())

	var postit_layout_suite: TestPostit3DLayout = TestPostit3DLayout.new()
	_run_suite("TestPostit3DLayout", postit_layout_suite.get_tests())

	var postit_canvas_suite: TestPostitCanvasMath = TestPostitCanvasMath.new()
	_run_suite("TestPostitCanvasMath", postit_canvas_suite.get_tests())

	var atmo_fx_suite: TestAtmosphereEventFx = TestAtmosphereEventFx.new()
	_run_suite("TestAtmosphereEventFx", atmo_fx_suite.get_tests())

	var volume_suite: TestBookThicknessVolume = TestBookThicknessVolume.new()
	_run_suite("TestBookThicknessVolume", volume_suite.get_tests())

	var pbr_suite: TestProceduralMaterialFactory = TestProceduralMaterialFactory.new()
	_run_suite("TestProceduralMaterialFactory", pbr_suite.get_tests())

	var atmo_prof_suite: TestProceduralAtmosphereProfile = TestProceduralAtmosphereProfile.new()
	_run_suite("TestProceduralAtmosphereProfile", atmo_prof_suite.get_tests())

	var mesh_bakery_suite: TestProceduralMeshBakery = TestProceduralMeshBakery.new()
	_run_suite("TestProceduralMeshBakery", mesh_bakery_suite.get_tests())

	var book_geom_suite: TestProceduralBookGeometry = TestProceduralBookGeometry.new()
	_run_suite("TestProceduralBookGeometry", book_geom_suite.get_tests())

	var optical_suite: TestProceduralOpticalFinish = TestProceduralOpticalFinish.new()
	_run_suite("TestProceduralOpticalFinish", optical_suite.get_tests())

	var page_composer_suite: TestProceduralPageComposer = TestProceduralPageComposer.new()
	_run_suite("TestProceduralPageComposer", page_composer_suite.get_tests())

	var lote19_suite: TestLote19DataFoundation = TestLote19DataFoundation.new()
	_run_suite("TestLote19DataFoundation", lote19_suite.get_tests())

	var lote20_suite: TestLote20SidecarAndSearch = TestLote20SidecarAndSearch.new()
	_run_suite("TestLote20SidecarAndSearch", lote20_suite.get_tests())

	var lote21a_suite: TestLote21aRenderAndShelfCore = TestLote21aRenderAndShelfCore.new()
	_run_suite("TestLote21aRenderAndShelfCore", lote21a_suite.get_tests())

	var lote21b_suite: TestLote21bShelfBlockMultimesh = TestLote21bShelfBlockMultimesh.new()
	_run_suite("TestLote21bShelfBlockMultimesh", lote21b_suite.get_tests())

	var lote22_suite: TestLote22DeskBookRig = TestLote22DeskBookRig.new()
	_run_suite("TestLote22DeskBookRig", lote22_suite.get_tests())

	var lote23_suite: TestLote23AudioMoodsMicrophysics = TestLote23AudioMoodsMicrophysics.new()
	_run_suite("TestLote23AudioMoodsMicrophysics", lote23_suite.get_tests())

	var lote24_suite: TestLote24ReaderManagerImport = TestLote24ReaderManagerImport.new()
	_run_suite("TestLote24ReaderManagerImport", lote24_suite.get_tests())

	var lote25_suite: TestLote25SceneIntegration = TestLote25SceneIntegration.new()
	_run_suite("TestLote25SceneIntegration", lote25_suite.get_tests())

	var lote25b_suite: TestLote25bGameHudAndPauseMenu = TestLote25bGameHudAndPauseMenu.new()
	_run_suite("TestLote25bGameHudAndPauseMenu", lote25b_suite.get_tests())

	var lote25c_suite: TestLote25cUiPolish = TestLote25cUiPolish.new()
	_run_suite("TestLote25cUiPolish", lote25c_suite.get_tests())

	var lote26_suite: TestLote26TactileDeskAndZoom = TestLote26TactileDeskAndZoom.new()
	_run_suite("TestLote26TactileDeskAndZoom", lote26_suite.get_tests())

	var lote27_suite: TestLote27TaygetaProgression = TestLote27TaygetaProgression.new()
	_run_suite("TestLote27TaygetaProgression", lote27_suite.get_tests())

	var lote28a_suite: TestLote28aPsychologicalEngineCore = TestLote28aPsychologicalEngineCore.new()
	_run_suite("TestLote28aPsychologicalEngineCore", lote28a_suite.get_tests())

	var lote28b_suite: TestLote28bPsychologicalSceneIntegration = TestLote28bPsychologicalSceneIntegration.new()
	_run_suite("TestLote28bPsychologicalSceneIntegration", lote28b_suite.get_tests())

	var lote28c_suite: TestLote28cApocryphalBooks = TestLote28cApocryphalBooks.new()
	_run_suite("TestLote28cApocryphalBooks", lote28c_suite.get_tests())

	var lote28d_suite: TestLote28dMengerNoclip = TestLote28dMengerNoclip.new()
	_run_suite("TestLote28dMengerNoclip", lote28d_suite.get_tests())

	var lote28e_suite: TestLote28eApocryphaDreamsAndReadingEffects = TestLote28eApocryphaDreamsAndReadingEffects.new()
	_run_suite("TestLote28eApocryphaDreamsAndReadingEffects", lote28e_suite.get_tests())

	var lote29a_suite: TestLote29aAdminDebugPanel = TestLote29aAdminDebugPanel.new()
	_run_suite("TestLote29aAdminDebugPanel", lote29a_suite.get_tests())

	var lote29b_suite: TestLote29bDiegeticEventPolish = TestLote29bDiegeticEventPolish.new()
	_run_suite("TestLote29bDiegeticEventPolish", lote29b_suite.get_tests())

	var lote29c_suite: TestLote29cBookSpreadsAndBinding = TestLote29cBookSpreadsAndBinding.new()
	_run_suite("TestLote29cBookSpreadsAndBinding", lote29c_suite.get_tests())

	var lote29d_suite: TestLote29dProceduralAudioOverhaul = TestLote29dProceduralAudioOverhaul.new()
	_run_suite("TestLote29dProceduralAudioOverhaul", lote29d_suite.get_tests())

	var lote29e_suite: TestLote29eRemainingDspPolish = TestLote29eRemainingDspPolish.new()
	_run_suite("TestLote29eRemainingDspPolish", lote29e_suite.get_tests())

	var lote29f_suite: TestLote29fAudioComfortAndBreath = TestLote29fAudioComfortAndBreath.new()
	_run_suite("TestLote29fAudioComfortAndBreath", lote29f_suite.get_tests())

	var lote30a_suite: TestLote30aI18nCoreAndUi = TestLote30aI18nCoreAndUi.new()
	_run_suite("TestLote30aI18nCoreAndUi", lote30a_suite.get_tests())

	var lote30b_suite: TestLote30bApocryphaI18nAndGlyphs = TestLote30bApocryphaI18nAndGlyphs.new()
	_run_suite("TestLote30bApocryphaI18nAndGlyphs", lote30b_suite.get_tests())

	var lote31a_suite: TestLote31aReaderImageModeAndDeskSwitch = TestLote31aReaderImageModeAndDeskSwitch.new()
	_run_suite("TestLote31aReaderImageModeAndDeskSwitch", lote31a_suite.get_tests())

	var lote31b_suite: TestLote31bLampAndRecentBookCraft = TestLote31bLampAndRecentBookCraft.new()
	_run_suite("TestLote31bLampAndRecentBookCraft", lote31b_suite.get_tests())

	var lote31c_suite: TestLote31cContextHintAnchor = TestLote31cContextHintAnchor.new()
	_run_suite("TestLote31cContextHintAnchor", lote31c_suite.get_tests())

	var lote31d_suite: TestLote31dZoomAndMasterVolume = TestLote31dZoomAndMasterVolume.new()
	_run_suite("TestLote31dZoomAndMasterVolume", lote31d_suite.get_tests())

	var lote32a_suite: TestLote32aInputCaptureAndTactile = TestLote32aInputCaptureAndTactile.new()
	_run_suite("TestLote32aInputCaptureAndTactile", lote32a_suite.get_tests())

	var lote32b_suite: TestLote32bEditorialTypography = TestLote32bEditorialTypography.new()
	_run_suite("TestLote32bEditorialTypography", lote32b_suite.get_tests())

	var lote32c_suite: TestLote32cApocryphaIllustrations = TestLote32cApocryphaIllustrations.new()
	_run_suite("TestLote32cApocryphaIllustrations", lote32c_suite.get_tests())

	var lote32d_suite: TestLote32dHd4000PerfHygiene = TestLote32dHd4000PerfHygiene.new()
	_run_suite("TestLote32dHd4000PerfHygiene", lote32d_suite.get_tests())

	var lote32e_suite: TestLote32eGl33VisualShaders = TestLote32eGl33VisualShaders.new()
	_run_suite("TestLote32eGl33VisualShaders", lote32e_suite.get_tests())

	var lote32f_suite: TestLote32fReleaseAndI18nHygiene = TestLote32fReleaseAndI18nHygiene.new()
	_run_suite("TestLote32fReleaseAndI18nHygiene", lote32f_suite.get_tests())

	var lote32g_suite: TestLote32gCircularFloorplanLayout = TestLote32gCircularFloorplanLayout.new()
	_run_suite("TestLote32gCircularFloorplanLayout", lote32g_suite.get_tests())

	var lote33a_suite: TestLote33aAnalyticalShadows = TestLote33aAnalyticalShadows.new()
	_run_suite("TestLote33aAnalyticalShadows", lote33a_suite.get_tests())

	var lote33b_suite: TestLote33bBackToBackApocrypha = TestLote33bBackToBackApocrypha.new()
	_run_suite("TestLote33bBackToBackApocrypha", lote33b_suite.get_tests())

	var lote33c_suite: TestLote33cUpdateChecker = TestLote33cUpdateChecker.new()
	_run_suite("TestLote33cUpdateChecker", lote33c_suite.get_tests())

	var lote33d_suite: TestLote33dRecentBooksStack = TestLote33dRecentBooksStack.new()
	_run_suite("TestLote33dRecentBooksStack", lote33d_suite.get_tests())

	var lote34_suite: TestLote34ArchivalDread = TestLote34ArchivalDread.new()
	_run_suite("TestLote34ArchivalDread", lote34_suite.get_tests())

	var lote35_suite: TestLote35MengerExpedition = TestLote35MengerExpedition.new()
	_run_suite("TestLote35MengerExpedition", lote35_suite.get_tests())

	var lote37a_suite: TestLote37aReleaseFixes = TestLote37aReleaseFixes.new()
	_run_suite("TestLote37aReleaseFixes", lote37a_suite.get_tests())

	var lote37b_suite: TestLote37bPerformanceOpt = TestLote37bPerformanceOpt.new()
	_run_suite("TestLote37bPerformanceOpt", lote37b_suite.get_tests())

	var lote37c_suite: TestLote37cTactileUx = TestLote37cTactileUx.new()
	_run_suite("TestLote37cTactileUx", lote37c_suite.get_tests())

	var lote37d_suite: TestLote37dLooseSheets = TestLote37dLooseSheets.new()
	_run_suite("TestLote37dLooseSheets", lote37d_suite.get_tests())

	var lote37e_suite: TestLote37eFinalPolish = TestLote37eFinalPolish.new()
	_run_suite("TestLote37eFinalPolish", lote37e_suite.get_tests())

	var lote38a_suite: TestLote38aDeskClock = TestLote38aDeskClock.new()
	_run_suite("TestLote38aDeskClock", lote38a_suite.get_tests())

	var lote38b_suite: TestLote38bFinalCraft = TestLote38bFinalCraft.new()
	_run_suite("TestLote38bFinalCraft", lote38b_suite.get_tests())

	var obsidian_core_suite: TestObsidianVaultCore = TestObsidianVaultCore.new()
	_run_suite("TestObsidianVaultCore", obsidian_core_suite.get_tests())

	SidecarRunner.shutdown_daemon()

	var total: int = _passed + _failed
	print("=== Resultado: TOTAL=%d | PASSED=%d | FAILED=%d ===" % [total, _passed, _failed])
	quit(1 if _failed > 0 else 0)


func _run_suite(suite_name: String, tests: Array[Dictionary]) -> void:
	for entry: Dictionary in tests:
		var test_name: String = str(entry.get("name", "unnamed"))
		var test_callable: Callable = entry.get("callable", Callable())
		var outcome: Variant = test_callable.call()
		if outcome is bool and (outcome as bool) == true:
			_passed += 1
			print("[PASS] %s.%s" % [suite_name, test_name])
		else:
			_failed += 1
			printerr("[FAIL] %s.%s" % [suite_name, test_name])