class CropCycleInfo {
  const CropCycleInfo({
    required this.id,
    required this.orchardId,
    required this.name,
    required this.startDate,
    required this.status,
    this.endDate,
    this.currentStageCode,
    this.currentStageName,
    this.currentStageExpectedEnd,
    this.pendingSync = false,
  });

  final String id;
  final String orchardId;
  final String name;
  final String startDate;
  final String status;
  final String? endDate;
  final String? currentStageCode;
  final String? currentStageName;
  final String? currentStageExpectedEnd;
  final bool pendingSync;

  bool get isOpen => status == 'OPEN';
}
