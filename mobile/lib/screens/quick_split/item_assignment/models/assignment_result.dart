import 'package:checks_frontend/models/bill_item.dart';
import 'package:checks_frontend/models/person.dart';

class AssignmentResult {
  final List<BillItem> items;
  final Person? birthdayPerson;

  const AssignmentResult({required this.items, this.birthdayPerson});
}
