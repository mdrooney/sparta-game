## Faux serveur de chat : IRC sur WebSocket, sur 127.0.0.1. Note ce que le client envoie.
class_name FakeChat
extends RefCounted

var port := 0
var welcome := true               ## répond à l'identification et au JOIN
var received: Array[String] = []  ## lignes du client, toutes connexions confondues
var joins := 0

var _tcp := TCPServer.new()
var _peer: WebSocketPeer


func _init() -> void:
	_tcp.listen(0, "127.0.0.1")
	port = _tcp.get_local_port()


func url() -> String:
	return "ws://127.0.0.1:%d" % port


func poll() -> void:
	if _tcp.is_connection_available():
		_peer = WebSocketPeer.new()
		_peer.outbound_buffer_size = 1 << 21
		_peer.max_queued_packets = 8192
		_peer.accept_stream(_tcp.take_connection())
	if _peer == null:
		return
	_peer.poll()
	while _peer.get_available_packet_count() > 0:
		for line in _peer.get_packet().get_string_from_utf8().split("\r\n", false):
			received.append(line)
			if line.begins_with("JOIN "):
				joins += 1
				if welcome:
					send(":tmi.twitch.tv 001 justinfan1 :Welcome, GLHF!\r\n:tmi.twitch.tv CAP * ACK :twitch.tv/tags\r\n")
					send(":justinfan1.tmi.twitch.tv 366 justinfan1 %s :End of /NAMES list\r\n" % line.get_slice(" ", 1))


func send(raw: String) -> void:
	_peer.send_text(raw)


func say(login: String, text: String, tags := "") -> void:
	send("%s:%s!%s@%s.tmi.twitch.tv PRIVMSG #sparte :%s\r\n" % ["@" + tags + " " if tags != "" else "", login, login, login, text])


## Coupure nette, sans adieu.
func cut() -> void:
	_peer.close(-1)
	_peer = null


func stop() -> void:
	if _peer:
		_peer.close(-1)
	_tcp.stop()
