import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

/// Persists a [CodedEnum] by its stable code, not its Dart name.
class CodedEnumConverter<T extends CodedEnum> extends TypeConverter<T, String> {
  const CodedEnumConverter(this.values);

  final List<T> values;

  @override
  T fromSql(String fromDb) => enumFromCode(values, fromDb);

  @override
  String toSql(T value) => value.code;
}
