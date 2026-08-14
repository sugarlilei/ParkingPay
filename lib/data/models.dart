enum SessionStatus { inLot, paid }

SessionStatus sessionStatusFromDb(String raw) {
  switch (raw) {
    case 'paid':
      return SessionStatus.paid;
    case 'in_lot':
    default:
      return SessionStatus.inLot;
  }
}

String sessionStatusToDb(SessionStatus status) {
  switch (status) {
    case SessionStatus.paid:
      return 'paid';
    case SessionStatus.inLot:
      return 'in_lot';
  }
}

class PlateRecord {
  PlateRecord({
    required this.id,
    required this.plateNo,
    required this.createdAt,
    required this.lastUsedAt,
    this.isDefault = false,
  });

  final int id;
  final String plateNo;
  final DateTime createdAt;
  final DateTime lastUsedAt;
  final bool isDefault;
}

class ParkingSession {
  ParkingSession({
    required this.id,
    required this.plateNo,
    required this.lotId,
    required this.lotName,
    required this.entryAt,
    required this.status,
    this.paidAt,
    this.exitDeadlineAt,
  });

  final int id;
  final String plateNo;
  final String lotId;
  final String lotName;
  final DateTime entryAt;
  final SessionStatus status;
  final DateTime? paidAt;
  final DateTime? exitDeadlineAt;
}

class ParkingOrder {
  ParkingOrder({
    required this.id,
    required this.sessionId,
    required this.plateNo,
    required this.amountFen,
    required this.paidAt,
    required this.exitDeadlineAt,
  });

  final int id;
  final int sessionId;
  final String plateNo;
  final int amountFen;
  final DateTime paidAt;
  final DateTime exitDeadlineAt;
}

sealed class QueryOutcome {}

class NotInLot extends QueryOutcome {}

class NoPaymentNeeded extends QueryOutcome {
  NoPaymentNeeded(this.session);
  final ParkingSession session;
}

class NeedPay extends QueryOutcome {
  NeedPay(this.session, this.amountFen);
  final ParkingSession session;
  final int amountFen;
}

class ShowVoucher extends QueryOutcome {
  ShowVoucher(this.session);
  final ParkingSession session;
}

class ParkingLot {
  ParkingLot({
    required this.id,
    required this.name,
    required this.qrRaw,
    required this.channel,
    this.launchUrl,
    required this.createdAt,
    required this.lastUsedAt,
    this.isDefault = false,
  });

  final int id;
  final String name;
  final String qrRaw;
  final String channel;
  final String? launchUrl;
  final DateTime createdAt;
  final DateTime lastUsedAt;
  final bool isDefault;
}
