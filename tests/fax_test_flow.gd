extends RefCounted

# Existing feature tests receive the physical document before testing their own feature.
# Full printing gates, calls and cancellation are covered by test_fax.gd.
static func receive(scene: Node) -> void:
	var shift: ShiftController = scene.get_node("ShiftController")
	if shift.document_ready or shift.phase != ShiftController.Phase.REQUEST:
		return
	var fax: FaxPrinter = scene.get_node("Fax")
	var tutorial: PhoneTutorial = scene.get_node("PhoneTutorial")
	if fax.state == FaxPrinter.State.WAITING:
		tutorial.skip()
	fax._process(fax.print_seconds)
	var desk: DeskCamera = scene.get_node("DeskCamera")
	var item: String = scene.get_node("OperatorUI").current_item
	var duration := desk.transition_seconds
	desk.transition_seconds = 0.001
	var transfer_duration := fax.transfer_seconds
	fax.transfer_seconds = 0.001
	assert(fax.collect())
	await fax.transfer.finished
	if item.is_empty():
		scene.get_node("OperatorUI").close()
	else:
		scene.get_node("OperatorUI").open_item(item)
	await scene.get_tree().create_timer(0.03).timeout
	desk.transition_seconds = duration
	fax.transfer_seconds = transfer_duration
