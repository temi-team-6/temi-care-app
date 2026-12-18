abstract interface class LiveSocket {
  Stream<dynamic> get messages;
  void send(String message);
  Future<void> close();
}
