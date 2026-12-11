class Turn {
  const Turn(this.role, this.text);

  final String role;
  final String text;

  Map<String, String> toJson() => <String, String>{
    'role': role,
    'content': text,
  };
}

abstract class Llm {
  Stream<String> chat(List<Turn> turns, {double temperature = 0.7});

  Future<String> json(List<Turn> turns);

  Future<bool> alive();
}
