Map<String, dynamic> asJsonMap(dynamic data) {
  if (data is Map<String, dynamic>) return data;
  if (data is Map) return Map<String, dynamic>.from(data);
  return <String, dynamic>{};
}

DateTime? parseFlexibleDate(dynamic raw) {
  if (raw == null) return null;
  if (raw is DateTime) return raw;
  final text = raw.toString().trim();
  if (text.isEmpty) return null;
  final parsed = DateTime.tryParse(text);
  if (parsed != null) return parsed;

  final hour24 = RegExp(
    r'^(\d{4}-\d{2}-\d{2})T24:(\d{2}:\d{2}(?:\.\d+)?)(.*)$',
  ).firstMatch(text);
  if (hour24 == null) return null;
  final midnight = DateTime.tryParse(
    '${hour24.group(1)}T00:${hour24.group(2)}${hour24.group(3)}',
  );
  return midnight?.add(const Duration(days: 1));
}

String portalAppointmentStatus(dynamic raw) {
  switch (raw?.toString().trim().toUpperCase()) {
    case 'REQUESTED':
      return 'REQUESTED';
    case 'PENDING':
      return 'PENDING';
    case 'CANCELLED':
    case 'CANCELED':
      return 'CANCELLED';
    case 'COMPLETED':
    case 'NO_SHOW':
      return 'COMPLETED';
    case 'CONFIRMED':
    case 'SCHEDULED':
    case 'RESCHEDULED':
    default:
      return 'CONFIRMED';
  }
}

String? portalVisitType(dynamic raw) {
  switch (raw?.toString().trim().toUpperCase()) {
    case 'IN_PERSON':
      return 'IN_PERSON';
    case 'TELEMEDICINE':
      return 'TELEMEDICINE';
    default:
      return null;
  }
}

String? _nullableText(dynamic raw) {
  if (raw == null) return null;
  final text = raw.toString();
  return text;
}

Map<String, dynamic> normalizeAppointmentSummaryJson(dynamic raw) {
  final json = asJsonMap(raw);
  final doctorRaw = json['doctor'] ?? json['staff'];
  final doctor = doctorRaw is Map
      ? asJsonMap(doctorRaw)
      : <String, dynamic>{
          'id': '',
          'name': 'Unassigned',
          'specialty': null,
          'avatarUrl': null,
        };
  if (doctor['name'] == null || doctor['name'].toString().trim().isEmpty) {
    final first = doctor['firstName']?.toString().trim() ?? '';
    final last = doctor['lastName']?.toString().trim() ?? '';
    final combined = '$first $last'.trim();
    doctor['name'] = combined.isEmpty ? 'Unassigned' : combined;
  }
  doctor['id'] = doctor['id']?.toString() ?? '';
  doctor['name'] = doctor['name'].toString();
  doctor['specialty'] = _nullableText(doctor['specialty']);
  doctor['avatarUrl'] = _nullableText(doctor['avatarUrl']);

  final scheduled =
      parseFlexibleDate(json['scheduledAt']) ??
      parseFlexibleDate(json['scheduledAtLocal']) ??
      parseFlexibleDate(json['date']) ??
      parseFlexibleDate(json['dateLocal']) ??
      DateTime.fromMillisecondsSinceEpoch(0);

  final normalized = <String, dynamic>{
    ...json,
    'id': json['id']?.toString() ?? '',
    'status': portalAppointmentStatus(json['status']),
    'scheduledAt': scheduled.toIso8601String(),
    'location': _nullableText(json['location']),
    'specialty': _nullableText(json['specialty']),
    'doctor': doctor,
  };
  final visitType = portalVisitType(json['visitType']);
  if (visitType != null) {
    normalized['visitType'] = visitType;
  } else {
    normalized.remove('visitType');
  }
  if (json['canReschedule'] is bool) {
    normalized['canReschedule'] = json['canReschedule'];
  } else {
    normalized.remove('canReschedule');
  }
  if (json['canCancel'] is bool) {
    normalized['canCancel'] = json['canCancel'];
  } else {
    normalized.remove('canCancel');
  }
  return normalized;
}

Map<String, dynamic> normalizeAppointmentDetailJson(dynamic raw) {
  final json = asJsonMap(raw);
  final normalized = normalizeAppointmentSummaryJson(json);
  normalized['reason'] = _nullableText(json['reason']);
  normalized['notes'] = _nullableText(json['notes']);
  final created = parseFlexibleDate(json['createdAt'] ?? json['createdAtLocal']);
  final updated = parseFlexibleDate(json['updatedAt'] ?? json['updatedAtLocal']);
  if (created != null) {
    normalized['createdAt'] = created.toIso8601String();
  } else {
    normalized.remove('createdAt');
  }
  if (updated != null) {
    normalized['updatedAt'] = updated.toIso8601String();
  } else {
    normalized.remove('updatedAt');
  }
  return normalized;
}

const _consultationStatuses = {'NORMAL', 'COMPLETED', 'ABNORMAL', 'PENDING'};

/// Returns null when the history item cannot be shown, so one bad row
/// does not fail the appointments screen.
Map<String, dynamic>? normalizeConsultationHistoryJson(dynamic raw) {
  final json = asJsonMap(raw);
  final id = json['id']?.toString() ?? '';
  if (id.isEmpty) return null;
  final status = json['resultStatus']?.toString().trim().toUpperCase();
  if (status == null || !_consultationStatuses.contains(status)) return null;
  final visited =
      parseFlexibleDate(json['visitedAt']) ??
      parseFlexibleDate(json['visitedAtLocal']) ??
      parseFlexibleDate(json['startTime']);
  if (visited == null) return null;
  final title = json['title']?.toString().trim();
  return {
    'id': id,
    'title': title == null || title.isEmpty ? 'Consultation' : title,
    'providerName': _nullableText(json['providerName']),
    'department': _nullableText(json['department']),
    'visitedAt': visited.toIso8601String(),
    'resultStatus': status,
  };
}
