// A small evaluator for the part of the Firestore rules language that firestore.rules uses, with an expression count.
//
// It runs the real rules text on a document the app builds, so a test can check the values and types the rules
// accept (int against double, null items, key names, lengths, allowed values) and how many expressions a request
// needs: Firestore stops at 1000 and then refuses the write as "permission denied".

/// Firestore's timestamp for request.time, compared by identity with the document's createdAt.
class RequestTime {
  const RequestTime();
}

const requestTime = RequestTime();

class RulesError implements Exception {
  final String message;
  RulesError(this.message);
  @override
  String toString() => 'RulesError: $message';
}

class _Fn {
  final List<String> params;
  final _Node body;
  _Fn(this.params, this.body);
}

abstract class _Node {}

class _Lit extends _Node {
  final Object? v;
  _Lit(this.v);
}

class _Id extends _Node {
  final String name;
  _Id(this.name);
}

class _ListLit extends _Node {
  final List<_Node> items;
  _ListLit(this.items);
}

class _Member extends _Node {
  final _Node target;
  final String name;
  _Member(this.target, this.name);
}

class _Index extends _Node {
  final _Node target, index;
  _Index(this.target, this.index);
}

class _Call extends _Node {
  final _Node callee; // _Id (a rules function) or _Member (a method)
  final List<_Node> args;
  _Call(this.callee, this.args);
}

class _Unary extends _Node {
  final String op;
  final _Node x;
  _Unary(this.op, this.x);
}

class _Binary extends _Node {
  final String op;
  final _Node a, b;
  _Binary(this.op, this.a, this.b);
}

class _Is extends _Node {
  final _Node x;
  final String type;
  _Is(this.x, this.type);
}

/// The functions of a rules file, ready to call.
class Rules {
  final Map<String, _Fn> _fns;
  Rules._(this._fns);

  /// Expressions evaluated by the last [call]: every literal, name, operator, member, index and call counts one.
  int count = 0;

  factory Rules.parse(String source) {
    final fns = <String, _Fn>{};
    final re = RegExp(r'function\s+(\w+)\s*\(([^)]*)\)\s*\{\s*return\s+(.*?);\s*\}', dotAll: true);
    for (final m in re.allMatches(source)) {
      final params = [for (final p in m[2]!.split(',')) if (p.trim().isNotEmpty) p.trim()];
      fns[m[1]!] = _Fn(params, _Parser(m[3]!).parseAll());
    }
    return Rules._(fns);
  }

  /// Calls rules function [name]; [auth] and the request time are what request.auth and request.time give.
  bool call(String name, List<Object?> args) {
    count = 0;
    return _callFn(name, args) == true;
  }

  Object? _callFn(String name, List<Object?> args) {
    final f = _fns[name] ?? (throw RulesError('no function $name'));
    if (f.params.length != args.length) throw RulesError('$name takes ${f.params.length} arguments');
    return _eval(f.body, {for (var i = 0; i < args.length; i++) f.params[i]: args[i]});
  }

  Object? _eval(_Node n, Map<String, Object?> env) {
    count++;
    switch (n) {
      case _Lit():
        return n.v;
      case _Id():
        if (n.name == 'request') return const _Request();
        if (!env.containsKey(n.name)) throw RulesError('unknown name ${n.name}');
        return env[n.name];
      case _ListLit():
        return [for (final i in n.items) _eval(i, env)];
      case _Member():
        final t = _eval(n.target, env);
        if (t is _Request) {
          if (n.name == 'time') return requestTime;
          throw RulesError('request.${n.name} is not modelled');
        }
        if (t is Map) {
          if (!t.containsKey(n.name)) throw RulesError('no key ${n.name}');
          return t[n.name];
        }
        throw RulesError('.${n.name} on ${t.runtimeType}');
      case _Index():
        final t = _eval(n.target, env), i = _eval(n.index, env);
        if (t is List && i is int) {
          if (i < 0 || i >= t.length) throw RulesError('index $i out of range');
          return t[i];
        }
        if (t is Map && i is String) {
          if (!t.containsKey(i)) throw RulesError('no key $i');
          return t[i];
        }
        throw RulesError('[$i] on ${t.runtimeType}');
      case _Call():
        final c = n.callee;
        if (c is _Id) return _callFn(c.name, [for (final a in n.args) _eval(a, env)]);
        if (c is _Member) {
          final t = _eval(c.target, env);
          return _method(t, c.name, [for (final a in n.args) _eval(a, env)]);
        }
        throw RulesError('bad call');
      case _Unary():
        final x = _eval(n.x, env);
        if (x is! bool) throw RulesError('! on ${x.runtimeType}');
        return !x;
      case _Is():
        final x = _eval(n.x, env);
        return switch (n.type) {
          'string' => x is String,
          'int' => x is int,
          'float' => x is double,
          'number' => x is num,
          'bool' => x is bool,
          'list' => x is List,
          'map' => x is Map,
          _ => throw RulesError('type ${n.type}'),
        };
      case _Binary():
        if (n.op == '&&' || n.op == '||') {
          final a = _eval(n.a, env);
          if (a is! bool) throw RulesError('${n.op} on ${a.runtimeType}');
          if (n.op == '&&' ? !a : a) return a; // short-circuit, as Firestore does
          final b = _eval(n.b, env);
          if (b is! bool) throw RulesError('${n.op} on ${b.runtimeType}');
          return b;
        }
        final a = _eval(n.a, env), b = _eval(n.b, env);
        switch (n.op) {
          case '==':
            return _eq(a, b);
          case '!=':
            return !_eq(a, b);
          case 'in':
            if (b is List) return b.any((x) => _eq(x, a));
            if (b is Map) return b.containsKey(a);
            throw RulesError('in on ${b.runtimeType}');
        }
        if (a is num && b is num) {
          return switch (n.op) { '<' => a < b, '<=' => a <= b, '>' => a > b, '>=' => a >= b, _ => throw RulesError(n.op) };
        }
        throw RulesError('${n.op} on ${a.runtimeType} and ${b.runtimeType}');
      default:
        throw RulesError('node ${n.runtimeType}');
    }
  }

  static bool _eq(Object? a, Object? b) {
    if (a is num && b is num) return a == b; // 1 == 1.0 in the rules
    if (a is List && b is List) return a.length == b.length && [for (var i = 0; i < a.length; i++) _eq(a[i], b[i])].every((x) => x);
    return a == b;
  }

  static Object? _method(Object? t, String name, List<Object?> args) {
    switch (name) {
      case 'size':
        if (t is String) return t.length;
        if (t is List) return t.length;
        if (t is Map) return t.length;
      case 'keys':
        if (t is Map) return [...t.keys];
      case 'hasOnly':
        if (t is List && args.single is List) return t.every((x) => (args.single as List).any((y) => _eq(x, y)));
      case 'concat':
        if (t is List && args.single is List) return [...t, ...args.single as List];
      case 'matches':
        if (t is String && args.single is String) return RegExp('^(?:${args.single})\$').hasMatch(t);
      case 'get':
        if (t is Map && args.length == 2) return t.containsKey(args[0]) ? t[args[0]] : args[1];
    }
    throw RulesError('${t.runtimeType}.$name(${args.length} arguments)');
  }
}

class _Request {
  const _Request();
}

class _Parser {
  final List<String> _t;
  var _i = 0;
  _Parser(String src) : _t = _tokens(src);

  static List<String> _tokens(String s) {
    final re = RegExp(r"\s+|//[^\n]*|('(?:[^'\\]|\\.)*')|(\d+(?:\.\d+)?)|(&&|\|\||==|!=|<=|>=|[A-Za-z_]\w*|[()\[\],.!<>])");
    final out = <String>[];
    var pos = 0;
    for (final m in re.allMatches(s)) {
      if (m.start != pos) throw RulesError('cannot read "${s.substring(pos, m.start)}"');
      pos = m.end;
      final tok = m[1] ?? m[2] ?? m[3];
      if (tok != null) out.add(tok);
    }
    if (pos != s.length) throw RulesError('cannot read "${s.substring(pos)}"');
    return out;
  }

  String? get _peek => _i < _t.length ? _t[_i] : null;
  String _next() => _i < _t.length ? _t[_i++] : throw RulesError('unexpected end');
  void _expect(String s) {
    final t = _next();
    if (t != s) throw RulesError('expected $s, got $t');
  }

  _Node parseAll() {
    final n = _or();
    if (_peek != null) throw RulesError('unexpected $_peek');
    return n;
  }

  _Node _or() {
    var a = _and();
    while (_peek == '||') {
      _next();
      a = _Binary('||', a, _and());
    }
    return a;
  }

  _Node _and() {
    var a = _cmp();
    while (_peek == '&&') {
      _next();
      a = _Binary('&&', a, _cmp());
    }
    return a;
  }

  _Node _cmp() {
    final a = _unary();
    final op = _peek;
    if (op == 'is') {
      _next();
      return _Is(a, _next());
    }
    if (const ['==', '!=', '<', '<=', '>', '>=', 'in'].contains(op)) {
      _next();
      return _Binary(op!, a, _unary());
    }
    return a;
  }

  _Node _unary() {
    if (_peek == '!') {
      _next();
      return _Unary('!', _unary());
    }
    return _postfix(_primary());
  }

  _Node _postfix(_Node n) {
    while (true) {
      if (_peek == '.') {
        _next();
        n = _Member(n, _next());
      } else if (_peek == '[') {
        _next();
        final i = _or();
        _expect(']');
        n = _Index(n, i);
      } else if (_peek == '(') {
        _next();
        n = _Call(n, _args(')'));
      } else {
        return n;
      }
    }
  }

  List<_Node> _args(String close) {
    final args = <_Node>[];
    if (_peek == close) {
      _next();
      return args;
    }
    while (true) {
      args.add(_or());
      final t = _next();
      if (t == close) return args;
      if (t != ',') throw RulesError('expected , or $close, got $t');
    }
  }

  _Node _primary() {
    final t = _next();
    if (t == '(') {
      final n = _or();
      _expect(')');
      return n;
    }
    if (t == '[') return _ListLit(_args(']'));
    if (t.startsWith("'")) return _Lit(t.substring(1, t.length - 1).replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!));
    if (RegExp(r'^\d').hasMatch(t)) return _Lit(t.contains('.') ? double.parse(t) : int.parse(t));
    if (t == 'true') return _Lit(true);
    if (t == 'false') return _Lit(false);
    if (t == 'null') return _Lit(null);
    return _Id(t);
  }
}
