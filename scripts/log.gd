extends Node

enum LogLevel { DEBUG, INFO, WARN, ERROR, NONE }

# Configurazione: usa DEBUG se nell'editor, altrimenti INFO
var current_filter_level: LogLevel = LogLevel.DEBUG if OS.is_debug_build() else LogLevel.INFO


func _process_log(l_type: LogLevel, l_label: String, color: String, args: Array):
	if l_type < current_filter_level:
		return

	var time = Time.get_datetime_dict_from_system()
	var timestamp = "%02d:%02d:%02d" % [time.hour, time.minute, time.second]

	# Recupero modulo chiamante tramite stack
	var caller = "Unknown"
	var stack = get_stack()
	if stack.size() > 2:
		# stack[2] è lo script che ha chiamato Log.info/debug
		caller = stack[2].source.get_file()

	# Unione argomenti (gestisce fino a 8 senza costringere all'array)
	var clean_args = args.filter(func(v): return str(v) != "")
	var msg = " ".join(clean_args)

	print_rich(
		(
			"[color=gray]%s[/color] [b][color=%s][%s][/color][/b] [color=gray][%s][/color] %s"
			% [timestamp, color, l_label, caller, msg]
		)
	)

	if l_type == LogLevel.WARN:
		push_warning("[%s] %s" % [caller, msg])
	if l_type == LogLevel.ERROR:
		push_error("[%s] %s" % [caller, msg])


# --- FUNZIONI PUBBLICHE (8 argomenti opzionali per simulare "infinito") ---


func debug(a = "", b = "", c = "", d = "", e = "", f = "", g = "", h = ""):
	_process_log(LogLevel.DEBUG, "DEBUG", "gray", [a, b, c, d, e, f, g, h])


func info(a = "", b = "", c = "", d = "", e = "", f = "", g = "", h = ""):
	_process_log(LogLevel.INFO, "INFO", "cyan", [a, b, c, d, e, f, g, h])


func warn(a = "", b = "", c = "", d = "", e = "", f = "", g = "", h = ""):
	_process_log(LogLevel.WARN, "WARN", "yellow", [a, b, c, d, e, f, g, h])


func error(a = "", b = "", c = "", d = "", e = "", f = "", g = "", h = ""):
	_process_log(LogLevel.ERROR, "ERROR", "red", [a, b, c, d, e, f, g, h])
