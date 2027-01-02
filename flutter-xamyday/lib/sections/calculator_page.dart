import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../core/i18n.dart';
import 'common.dart';

// Port of web routes.calc (life-app/index.html ~2723-2958): three modes
// (basic, scientific, converter), the info card, the expression evaluator
// (evaluateMathExpression), the unit converter (CONV_UNITS / convertValue),
// and the electrical solver (setupElectricCalc). Sounds are browser-only and
// are not ported.

String _tr(String ar, String en) => I18n.ar ? ar : en;

/// Web globals (calcMode, calcInfoOpen, basicExpr, sciExpr, sciResult, sciAngle,
/// convCategory, convFromUnit, convToUnit, convValue). They survive leaving the
/// page, as the web's module-level variables do.
class _CalcMemory {
  static String mode = 'basic';
  static bool infoOpen = false;
  static String basicExpr = '';
  static String sciExpr = '';
  static String sciResult = '';
  static String sciAngle = 'deg';
  static String convCategory = 'length';
  static String convFromUnit = 'cm';
  static String convToUnit = 'm';
  static String convValue = '';
}

/// JavaScript Number -> String conversion, as used by the web's String(x) and template strings.
String jsNumber(double v) {
  if (v.isNaN) return 'NaN';
  if (v.isInfinite) return v > 0 ? 'Infinity' : '-Infinity';
  if (v == 0) return '0';
  if (v == v.truncateToDouble() && v.abs() < 1e21) return v.toStringAsFixed(0);
  return v.toString();
}

/// JavaScript Number(string) for the numeric inputs. Returns NaN when invalid.
double jsParseNumber(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return 0;
  if (!RegExp(r'^[+-]?(\d+\.?\d*|\.\d+)(e[+-]?\d+)?$', caseSensitive: false).hasMatch(s)) return double.nan;
  return _toDouble(s);
}

/// Parses a numeric literal the way JS does, accepting "2.", ".5" and "2.e3".
double _toDouble(String s) {
  var t = s;
  if (t.startsWith('.')) t = '0$t';
  if (t.startsWith('+')) t = t.substring(1);
  t = t.replaceFirstMapped(RegExp(r'\.(?=[eE]|$)'), (m) => '.0');
  t = t.replaceFirstMapped(RegExp(r'^(-?)\.'), (m) => '${m[1]}0.');
  return double.parse(t);
}

/// Port of JS Math.round for the precision step.
double _jsRound(double x) => (x + 0.5).floorToDouble();

// ---------------------------------------------------------------- evaluator

enum _TokType { number, name, op }

class _Tok {
  const _Tok(this.type, this.sv, [this.nv = 0]);
  final _TokType type;
  final String sv;
  final double nv;
}

/// Port of web evaluateMathExpression(expression, angleMode).
double evaluateMathExpression(String expression, [String angleMode = 'rad']) {
  final source = expression
      .replaceAll('×', '*')
      .replaceAll('÷', '/')
      .replaceAll('√', 'sqrt')
      .replaceAll('²', '^2')
      .replaceAll('³', '^3')
      .replaceAll(RegExp(r'\s+'), '');
  final tokens = <_Tok>[];
  final numRe = RegExp(r'^(?:\d+\.?\d*|\.\d+)(?:e[+-]?\d+)?', caseSensitive: false);
  final wordRe = RegExp(r'^[a-zA-Z]+|^π');
  var i = 0;
  while (i < source.length) {
    final rest = source.substring(i);
    final number = numRe.firstMatch(rest);
    if (number != null) {
      tokens.add(_Tok(_TokType.number, number[0]!, _toDouble(number[0]!)));
      i += number[0]!.length;
      continue;
    }
    final word = wordRe.firstMatch(rest);
    if (word != null) {
      final lower = word[0]!.toLowerCase();
      tokens.add(_Tok(_TokType.name, lower == 'pi' ? 'π' : lower));
      i += word[0]!.length;
      continue;
    }
    final ch = source[i];
    if ('+-*/^()%!'.contains(ch)) {
      tokens.add(_Tok(_TokType.op, ch));
      i++;
      continue;
    }
    throw const FormatException('Invalid character');
  }
  if (tokens.isEmpty) throw const FormatException('Empty expression');
  final parser = _MathParser(tokens, angleMode);
  final result = parser.parseAll();
  if (!result.isFinite) throw const FormatException('Invalid result');
  final rounded = _jsRound(result * 1e10) / 1e10;
  if (!rounded.isFinite) throw const FormatException('Result overflow');
  return rounded;
}

class _MathParser {
  _MathParser(this.tokens, this.angleMode);
  final List<_Tok> tokens;
  final String angleMode;
  int pos = 0;

  _Tok? _peek() => pos < tokens.length ? tokens[pos] : null;
  _Tok? _take() => pos < tokens.length ? tokens[pos++] : null;

  double _toRad(double v) => angleMode == 'deg'
      ? v * 3.141592653589793 / 180
      : angleMode == 'grad'
          ? v * 3.141592653589793 / 200
          : v;
  double _fromRad(double v) => angleMode == 'deg'
      ? v * 180 / 3.141592653589793
      : angleMode == 'grad'
          ? v * 200 / 3.141592653589793
          : v;

  late final Map<String, double Function(double)> _funcs = {
    'sin': (v) => _dartSin(_toRad(v)),
    'cos': (v) => _dartCos(_toRad(v)),
    'tan': (v) {
      final a = _toRad(v);
      if (_dartCos(a).abs() < 1e-14) throw const FormatException('Undefined tangent');
      return _dartTan(a);
    },
    'asin': (v) => _fromRad(_dartAsin(v)),
    'acos': (v) => _fromRad(_dartAcos(v)),
    'atan': (v) => _fromRad(_dartAtan(v)),
    'sqrt': (v) => _dartSqrt(v),
    'cbrt': (v) => v < 0 ? -_dartPow(-v, 1 / 3) : _dartPow(v, 1 / 3),
    'ln': (v) => _dartLog(v),
    'log': (v) => _dartLog(v) / math.ln10,
    'abs': (v) => v.abs(),
    'exp': (v) => _dartExp(v),
  };

  static double _factorial(double v) {
    if (v < 0 || v != v.truncateToDouble() || v > 170) throw const FormatException('Invalid factorial');
    var r = 1.0;
    for (var n = 2; n <= v; n++) {
      r *= n;
    }
    return r;
  }

  double _prefix() {
    final tok = _take();
    if (tok == null) throw const FormatException('Incomplete expression');
    if (tok.type == _TokType.number) return tok.nv;
    if (tok.type == _TokType.op && (tok.sv == '+' || tok.sv == '-')) {
      final v = _parse(25);
      return tok.sv == '-' ? -v : v;
    }
    if (tok.type == _TokType.op && tok.sv == '(') {
      final v = _parse(0);
      final close = _take();
      if (close == null || close.sv != ')') throw const FormatException('Missing closing parenthesis');
      return v;
    }
    if (tok.type == _TokType.name) {
      if (tok.sv == 'π') return 3.141592653589793;
      if (tok.sv == 'e') return 2.718281828459045;
      final fn = _funcs[tok.sv];
      if (fn != null) {
        final open = _peek();
        if (open == null || open.sv != '(') throw const FormatException('Function needs parentheses');
        _take();
        final v = _parse(0);
        final close = _take();
        if (close == null || close.sv != ')') throw const FormatException('Missing function parenthesis');
        return fn(v);
      }
      throw const FormatException('Unknown function');
    }
    throw const FormatException('Unexpected token');
  }

  double _parse(int minBp) {
    var left = _prefix();
    while (true) {
      final tok = _peek();
      if (tok == null) break;
      if (tok.type == _TokType.op && (tok.sv == '!' || tok.sv == '%')) {
        if (40 < minBp) break;
        _take();
        left = tok.sv == '!' ? _factorial(left) : left / 100;
        continue;
      }
      var op = tok.sv;
      var implicit = false;
      if (tok.type == _TokType.number || tok.type == _TokType.name || (tok.type == _TokType.op && op == '(')) {
        op = '*';
        implicit = true;
      } else if (tok.type != _TokType.op || !['+', '-', '*', '/', '^'].contains(op)) {
        break;
      }
      final bp = (op == '+' || op == '-') ? 10 : (op == '*' || op == '/') ? 20 : 30;
      if (bp < minBp) break;
      if (!implicit) _take();
      final right = _parse(op == '^' ? bp : bp + 1);
      if (op == '+') {
        left += right;
      } else if (op == '-') {
        left -= right;
      } else if (op == '*') {
        left *= right;
      } else if (op == '/') {
        if (right == 0) throw const FormatException('Division by zero');
        left /= right;
      } else {
        left = _dartPow(left, right);
      }
    }
    return left;
  }

  double parseAll() {
    final result = _parse(0);
    if (pos != tokens.length) throw const FormatException('Invalid result');
    return result;
  }
}

// dart:math wrappers, kept together so the parser reads like the web source.
double _dartLog(double v) => math.log(v);
double _dartSin(double v) => math.sin(v);
double _dartCos(double v) => math.cos(v);
double _dartTan(double v) => math.tan(v);
double _dartAsin(double v) => math.asin(v);
double _dartAcos(double v) => math.acos(v);
double _dartAtan(double v) => math.atan(v);
double _dartSqrt(double v) => math.sqrt(v);
double _dartExp(double v) => math.exp(v);
double _dartPow(double a, double b) => math.pow(a, b).toDouble();

/// Basic-mode operand sign toggle (web toggleBasicOperandSign).
String toggleBasicOperandSign(String expression) {
  final trimmed = expression.replaceAll(RegExp(r'\s+$'), '');
  if (trimmed.isEmpty) return '-';
  final end = trimmed.length;
  final tokenMatch = RegExp(r'(?:π|e|(?:\d+\.?\d*|\.\d+)(?:e[+-]?\d+)?|\))$', caseSensitive: false).firstMatch(trimmed);
  if (tokenMatch == null) return trimmed;
  final token = tokenMatch.group(0)!;
  int start;
  if (token[0] == ')') {
    var depth = 0;
    var open = -1;
    for (var i = end - 1; i >= 0; i--) {
      if (trimmed[i] == ')') {
        depth++;
      } else if (trimmed[i] == '(') {
        depth--;
        if (depth == 0) {
          open = i;
          break;
        }
      }
    }
    if (open < 0) return trimmed;
    final fn = RegExp(r'[A-Za-z]+$').firstMatch(trimmed.substring(0, open));
    start = fn != null ? open - fn.group(0)!.length : open;
  } else {
    start = end - token.length;
  }
  final before = trimmed.substring(0, start);
  final previous = before.isEmpty ? '' : before[before.length - 1];
  final beforeMinus = before.isEmpty ? '' : before.substring(0, before.length - 1);
  final previousBefore = beforeMinus.isEmpty ? '' : beforeMinus[beforeMinus.length - 1];
  final isUnaryMinus = previous == '-' && (previousBefore.isEmpty || '+-*/×÷^('.contains(previousBefore));
  if (isUnaryMinus) return before.substring(0, before.length - 1) + trimmed.substring(start);
  final endsWithOperand = previous.isNotEmpty && RegExp(r'[0-9.πe)]', caseSensitive: false).hasMatch(previous);
  return before + (endsWithOperand ? '*-' : '-') + trimmed.substring(start);
}

// ---------------------------------------------------------------- page

class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key});
  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  void _setMode(String mode) {
    setState(() {
      _CalcMemory.mode = mode;
      _CalcMemory.infoOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final mode = _CalcMemory.mode;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: 'basic', label: Text(_tr('الحاسبة', 'Calculator'), overflow: TextOverflow.ellipsis)),
                        ButtonSegment(value: 'sci', label: Text(_tr('علمية', 'Scientific'), overflow: TextOverflow.ellipsis)),
                        ButtonSegment(value: 'conv', label: Text(_tr('تحويل', 'Converter'), overflow: TextOverflow.ellipsis)),
                      ],
                      selected: {mode},
                      onSelectionChanged: (s) => _setMode(s.first),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Info',
                    icon: const Text('?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    onPressed: () => setState(() => _CalcMemory.infoOpen = !_CalcMemory.infoOpen),
                  ),
                ]),
                if (_CalcMemory.infoOpen) _CalcInfoCard(mode: mode),
                const SizedBox(height: 8),
                if (mode == 'basic')
                  const _BasicCalc()
                else if (mode == 'sci')
                  const _SciCalc()
                else
                  _ConverterSection(key: ValueKey('conv-section-${_CalcMemory.convCategory}')),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CalcInfoCard extends StatelessWidget {
  const _CalcInfoCard({required this.mode});
  final String mode;

  @override
  Widget build(BuildContext context) {
    final String title;
    final String desc;
    final List<String> features;
    final String note;
    if (mode == 'basic') {
      title = _tr('الحاسبة العادية', 'Basic Calculator');
      desc = _tr('حاسبة بسيطة للعمليات الحسابية اليومية.', 'A simple calculator for daily arithmetic operations.');
      features = [
        _tr('جمع، طرح، ضرب، قسمة', 'Add, subtract, multiply, divide'),
        _tr('الجذر التربيعي والأس (x²، xʸ)', 'Square root and power (x², xʸ)'),
        _tr('الأقواس للتجميع', 'Parentheses for grouping'),
        _tr('حساب النسب المئوية', 'Percentage calculations'),
      ];
      note = _tr('النتيجة تظهر فوراً عند الضغط على =', 'The result appears immediately when you press =');
    } else if (mode == 'sci') {
      title = _tr('الحاسبة العلمية', 'Scientific Calculator');
      desc = _tr('حاسبة متقدمة للعمليات المثلثية واللوغاريتمية والأسية.', 'Advanced calculator with trigonometric, logarithmic and power functions.');
      features = [
        _tr('المثلثية: sin، cos، tan والمعاكسة', 'Trigonometric: sin, cos, tan and inverses'),
        _tr('اللوغاريتمية: ln، log', 'Logarithmic: ln, log'),
        _tr('الجذور: √، ∛', 'Roots: √, ∛'),
        _tr('الأسس والمضروب: x²، x³، n!', 'Powers and factorial: x², x³, n!'),
        _tr('الثوابت: π، e', 'Constants: π, e'),
      ];
      note = _tr('اختر DEG أو RAD أو GRAD لزوايا المثلثية', 'Choose DEG, RAD or GRAD for trigonometric angles');
    } else {
      title = _tr('محوّل الوحدات', 'Unit Converter');
      desc = _tr('تحويل بين مختلف وحدات القياس.', 'Convert between different units of measurement.');
      features = [
        _tr('12 فئة (طول، وزن، حرارة...)', '12 categories (length, weight, temperature...)'),
        _tr('وحدات كهربائية (V، A، W، Ω، F، Hz)', 'Electrical units (V, A, W, Ω, F, Hz)'),
        _tr('تحويل مباشر أثناء الكتابة', 'Live conversion while typing'),
        _tr('زر التبديل ⇄ لعكس الوحدات', 'Swap button ⇄ to reverse units'),
      ];
      note = _tr('اضغط على أي فئة بالأعلى، يبقى الشريط على اختيارك', 'Tap any category above, the bar stays on your choice');
    }
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(desc),
          const SizedBox(height: 8),
          Text('${_tr('المميزات', 'Features')}:', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
          for (final f in features)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('• $f'),
            ),
          const SizedBox(height: 8),
          Text(note, style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

enum _KeyKind { normal, op, eq }

/// A calculator key. Ops and = get the accent styling used by the web's .op and .eq classes.
class _CalcKey extends StatelessWidget {
  const _CalcKey({required this.label, required this.onTap, this.kind = _KeyKind.normal, this.fontSize = 20});
  final String label;
  final VoidCallback onTap;
  final _KeyKind kind;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final text = Text(label, style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700));
    final scheme = Theme.of(context).colorScheme;
    if (kind == _KeyKind.eq) {
      return FilledButton(onPressed: onTap, child: text);
    }
    if (kind == _KeyKind.op) {
      return FilledButton.tonal(
        onPressed: onTap,
        style: FilledButton.styleFrom(foregroundColor: scheme.primary),
        child: text,
      );
    }
    return FilledButton.tonal(onPressed: onTap, child: text);
  }
}

/// Long-press repeat for the delete key (web bindCalcLongDelete): one delete on
/// a short tap, and after 420 ms a delete every 75 ms while held.
class _HoldRepeat extends StatefulWidget {
  const _HoldRepeat({required this.onAction, required this.child});
  final VoidCallback onAction;
  final Widget child;

  @override
  State<_HoldRepeat> createState() => _HoldRepeatState();
}

class _HoldRepeatState extends State<_HoldRepeat> {
  Timer? _delay;
  Timer? _repeat;
  bool _held = false;
  bool _didRepeat = false;

  void _stop() {
    _delay?.cancel();
    _delay = null;
    _repeat?.cancel();
    _repeat = null;
  }

  void _down(PointerDownEvent e) {
    if (e.kind == PointerDeviceKind.mouse && e.buttons != kPrimaryButton) return;
    _held = true;
    _didRepeat = false;
    _delay = Timer(const Duration(milliseconds: 420), () {
      if (!_held) return;
      _didRepeat = true;
      widget.onAction();
      _repeat = Timer.periodic(const Duration(milliseconds: 75), (_) {
        if (_held) widget.onAction();
      });
    });
  }

  void _up(PointerUpEvent e) {
    if (!_held) return;
    _held = false;
    _stop();
    if (!_didRepeat) widget.onAction();
  }

  void _cancel(PointerCancelEvent e) {
    _held = false;
    _stop();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _cancel,
      child: widget.child,
    );
  }
}

class _BasicCalc extends StatefulWidget {
  const _BasicCalc();
  @override
  State<_BasicCalc> createState() => _BasicCalcState();
}

class _BasicCalcState extends State<_BasicCalc> {
  static const _keys = [
    'C', '⌫', '(', ')', '√',
    '7', '8', '9', '÷', '^',
    '4', '5', '6', '×', '²',
    '1', '2', '3', '-', '+',
    '±', '0', '.', '%', '=',
  ];

  void _delete() {
    final e = _CalcMemory.basicExpr;
    setState(() => _CalcMemory.basicExpr = e.isEmpty ? e : e.substring(0, e.length - 1));
  }

  void _press(String k) {
    var e = _CalcMemory.basicExpr;
    switch (k) {
      case 'C':
        e = '';
        break;
      case '=':
        if (e.isEmpty) return;
        try {
          e = jsNumber(evaluateMathExpression(e, 'rad'));
        } catch (_) {
          showToast(context, _tr('قيمة غير صحيحة', 'Invalid value'));
          return;
        }
        break;
      case '±':
        e = toggleBasicOperandSign(e);
        break;
      case '√':
        e += '√(';
        break;
      case '+':
      case '-':
      case '×':
      case '÷':
      case '^':
        {
          // Web: ''.includes('') is true, so an operator on an empty expression is kept.
          final last = e.isEmpty ? '' : e[e.length - 1];
          if ('+-×÷^'.contains(last)) {
            e = (e.isEmpty ? '' : e.substring(0, e.length - 1)) + k;
          } else {
            e += k;
          }
        }
        break;
      default:
        e += k;
    }
    setState(() => _CalcMemory.basicExpr = e);
  }

  @override
  Widget build(BuildContext context) {
    final expr = _CalcMemory.basicExpr;
    return Column(
      children: [
        Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: Text(expr.isEmpty ? '0' : expr, style: const TextStyle(fontSize: 32)),
          ),
        ),
        GridView.count(
          crossAxisCount: 5,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 7,
          crossAxisSpacing: 7,
          childAspectRatio: 1.3,
          children: [
            for (final k in _keys)
              if (k == '⌫')
                _HoldRepeat(
                  onAction: _delete,
                  child: FilledButton.tonal(onPressed: () {}, child: const Text('⌫', style: TextStyle(fontSize: 20))),
                )
              else
                _CalcKey(
                  label: k,
                  onTap: () => _press(k),
                  kind: k == '=' ? _KeyKind.eq : const {'+', '-', '×', '÷', '^', '%'}.contains(k) ? _KeyKind.op : _KeyKind.normal,
                ),
          ],
        ),
      ],
    );
  }
}

class _SciCalc extends StatefulWidget {
  const _SciCalc();
  @override
  State<_SciCalc> createState() => _SciCalcState();
}

class _SciCalcState extends State<_SciCalc> {
  // Rows of (label, key) pairs, matching the web's .sci-grid buttons.
  static const _rows = <List<(String, String)>>[
    [('sin', 'sin('), ('cos', 'cos('), ('tan', 'tan('), ('sin⁻¹', 'asin('), ('cos⁻¹', 'acos('), ('tan⁻¹', 'atan(')],
    [('ln', 'ln('), ('log', 'log('), ('√', '√('), ('∛', 'cbrt('), ('|x|', 'abs('), ('1/x', '1/(')],
    [('π', 'π'), ('e', 'e'), ('x²', '^2'), ('x³', '^3'), ('xʸ', '^'), ('n!', '!')],
    [('C', 'C'), ('⌫', '⌫'), ('%', '%'), ('÷', '/'), ('×', '*'), ('−', '-')],
    [('7', '7'), ('8', '8'), ('9', '9'), ('(', '('), (')', ')'), ('+', '+')],
    [('4', '4'), ('5', '5'), ('6', '6'), ('1', '1'), ('2', '2'), ('3', '3')],
    [('0', '0'), ('.', '.'), ('10ˣ', '10^'), ('eˣ', 'exp(')],
  ];

  void _recomputeIfNeeded() {
    if (_CalcMemory.sciExpr.isNotEmpty && _CalcMemory.sciResult.isNotEmpty && _CalcMemory.sciResult != 'Error') {
      _CalcMemory.sciResult = _sciEval();
    }
  }

  /// Web evalSciExpr with error -> 'Error'.
  String _sciEval() {
    try {
      return jsNumber(evaluateMathExpression(_CalcMemory.sciExpr, _CalcMemory.sciAngle));
    } catch (_) {
      return 'Error';
    }
  }

  void _setAngle(String a) {
    setState(() {
      _CalcMemory.sciAngle = a;
      _recomputeIfNeeded();
    });
  }

  void _press(String k) {
    setState(() {
      if (k == 'C') {
        _CalcMemory.sciExpr = '';
        _CalcMemory.sciResult = '';
      } else {
        _CalcMemory.sciExpr += k;
      }
    });
  }

  void _delete() {
    setState(() {
      final e = _CalcMemory.sciExpr;
      _CalcMemory.sciExpr = e.isEmpty ? e : e.substring(0, e.length - 1);
      _CalcMemory.sciResult = '';
    });
  }

  void _equals() {
    setState(() {
      _CalcMemory.sciResult = _sciEval();
    });
  }

  Widget _angleTab(String value) {
    final active = _CalcMemory.sciAngle == value;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: active
            ? FilledButton(onPressed: () => _setAngle(value), child: Text(value.toUpperCase()))
            : OutlinedButton(onPressed: () => _setAngle(value), child: Text(value.toUpperCase())),
      ),
    );
  }

  String get _angleHint {
    switch (_CalcMemory.sciAngle) {
      case 'deg':
        return _tr('درجات — الدائرة الكاملة = 360°', 'Degrees — full circle = 360°');
      case 'rad':
        return _tr('راديان — الدائرة الكاملة = 2π', 'Radians — full circle = 2π');
      default:
        return _tr('جراديان — الدائرة الكاملة = 400', 'Gradians — full circle = 400');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          _angleTab('deg'),
          _angleTab('rad'),
          _angleTab('grad'),
        ]),
        const SizedBox(height: 4),
        Text(_angleHint, textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Text(_CalcMemory.sciExpr.isEmpty ? '0' : _CalcMemory.sciExpr, style: const TextStyle(fontSize: 18)),
              ),
              const SizedBox(height: 4),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Text(_CalcMemory.sciResult, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final row in _rows)
          SizedBox(
            height: 46,
            child: Row(children: [
              for (final (label, key) in row)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(2.5),
                    child: key == '⌫'
                        ? _HoldRepeat(
                            onAction: _delete,
                            child: FilledButton.tonal(
                              onPressed: () {},
                              style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                              child: Text(label, style: const TextStyle(fontSize: 15)),
                            ),
                          )
                        : _CalcKey(
                            label: label,
                            fontSize: 15,
                            kind: const {'%', '/', '*', '-', '+'}.contains(key) ? _KeyKind.op : _KeyKind.normal,
                            onTap: () => _press(key),
                          ),
                  ),
                ),
              // The last row has four keys; pad it to the six-column grid.
              for (var i = row.length; i < 6; i++) const Expanded(child: SizedBox()),
            ]),
          ),
        const SizedBox(height: 6),
        FilledButton(
          onPressed: _equals,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          child: const Text('=', style: TextStyle(fontSize: 18)),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- converter

class _Unit {
  const _Unit(this.name, this.factor, [this.special = false]);
  final String name;
  final double factor;
  final bool special;
}

class _Category {
  const _Category(this.nameAr, this.nameEn, this.units);
  final String nameAr;
  final String nameEn;
  final Map<String, _Unit> units;
}

// Port of CONV_UNITS (life-app/index.html line 2899). Order matches the web's Object.keys.
const Map<String, _Category> _convUnits = {
  'length': _Category('الطول', 'Length', {
    'mm': _Unit('mm', 0.001), 'cm': _Unit('cm', 0.01), 'm': _Unit('m', 1), 'km': _Unit('km', 1000),
    'in': _Unit('in', 0.0254), 'ft': _Unit('ft', 0.3048), 'yd': _Unit('yd', 0.9144), 'mi': _Unit('mi', 1609.344),
    'nmi': _Unit('nmi', 1852),
  }),
  'weight': _Category('الوزن', 'Weight', {
    'mg': _Unit('mg', 0.000001), 'g': _Unit('g', 0.001), 'kg': _Unit('kg', 1), 't': _Unit('t', 1000),
    'oz': _Unit('oz', 0.028349523125), 'lb': _Unit('lb', 0.45359237), 'st': _Unit('st', 6.35029318),
    'ton': _Unit('ton (US short ton)', 907.18474),
  }),
  'temp': _Category('الحرارة', 'Temperature', {
    'C': _Unit('°C', 0, true), 'F': _Unit('°F', 0, true), 'K': _Unit('K', 0, true), 'R': _Unit('°R', 0, true),
  }),
  'speed': _Category('السرعة', 'Speed', {
    'mps': _Unit('m/s', 1), 'kmh': _Unit('km/h', 1 / 3.6), 'mph': _Unit('mph', 0.44704),
    'knot': _Unit('kn', 1852 / 3600), 'fps': _Unit('ft/s', 0.3048), 'mach': _Unit('Mach (approx.)', 343),
  }),
  'data': _Category('البيانات', 'Data', {
    'bit': _Unit('bit', 0.125), 'B': _Unit('B', 1), 'KB': _Unit('KiB', 1024), 'MB': _Unit('MiB', 1048576),
    'GB': _Unit('GiB', 1073741824), 'TB': _Unit('TiB', 1099511627776),
  }),
  'pressure': _Category('الضغط', 'Pressure', {
    'Pa': _Unit('Pa', 1), 'kPa': _Unit('kPa', 1000), 'bar': _Unit('bar', 100000), 'atm': _Unit('atm', 101325),
    'psi': _Unit('psi', 6894.76), 'mmHg': _Unit('mmHg', 133.322),
  }),
  'area': _Category('المساحة', 'Area', {
    'mm2': _Unit('mm²', 0.000001), 'cm2': _Unit('cm²', 0.0001), 'm2': _Unit('m²', 1), 'km2': _Unit('km²', 1000000),
    'ha': _Unit('ha', 10000), 'acre': _Unit('acre', 4046.86), 'ft2': _Unit('ft²', 0.092903),
  }),
  'time': _Category('الوقت', 'Time', {
    'ms': _Unit('ms', 0.001), 's': _Unit('s', 1), 'min': _Unit('min', 60), 'h': _Unit('h', 3600),
    'd': _Unit('d', 86400), 'wk': _Unit('wk', 604800), 'mo': _Unit('mo', 2629746), 'yr': _Unit('yr', 31556952),
  }),
  'volume': _Category('الحجم', 'Volume', {
    'ml': _Unit('mL', 0.001), 'L': _Unit('L', 1), 'm3': _Unit('m³', 1000), 'cm3': _Unit('cm³', 0.001),
    'gal': _Unit('gal', 3.78541), 'qt': _Unit('qt', 0.946353), 'pt': _Unit('pt', 0.473176), 'cup': _Unit('cup', 0.236588),
  }),
  'energy': _Category('الطاقة', 'Energy', {
    'J': _Unit('J', 1), 'kJ': _Unit('kJ', 1000), 'cal': _Unit('cal', 4.184), 'kcal': _Unit('kcal', 4184),
    'Wh': _Unit('Wh', 3600), 'kWh': _Unit('kWh', 3600000), 'eV': _Unit('eV', 1.602176634e-19),
  }),
  'elec': _Category('كهرباء', 'Electricity', {}),
  'angle': _Category('الزوايا', 'Angle', {
    'deg': _Unit('°', 1), 'rad': _Unit('rad', 57.2957795), 'grad': _Unit('grad', 0.9),
    'arcmin': _Unit("'", 1 / 60), 'arcsec': _Unit('"', 1 / 3600), 'turn': _Unit('turn', 360),
  }),
};

/// Port of convertValue (web line 2932).
double convertValue(double v, String cat, String from, String to) {
  final c = _convUnits[cat];
  final u = c?.units[from];
  final u2 = c?.units[to];
  if (c == null || u == null || u2 == null || !v.isFinite) throw const FormatException('Invalid conversion');
  if (cat == 'temp') {
    double celsius;
    if (from == 'C') {
      celsius = v;
    } else if (from == 'F') {
      celsius = (v - 32) * 5 / 9;
    } else if (from == 'K') {
      celsius = v - 273.15;
    } else if (from == 'R') {
      celsius = v * 5 / 9 - 273.15;
    } else {
      throw const FormatException('Invalid temperature unit');
    }
    if (celsius < -273.15 - 1e-9) throw const FormatException('Below absolute zero');
    if (to == 'C') return celsius;
    if (to == 'F') return celsius * 9 / 5 + 32;
    if (to == 'K') return celsius + 273.15;
    if (to == 'R') return (celsius + 273.15) * 9 / 5;
    throw const FormatException('Invalid temperature unit');
  }
  final base = v * u.factor;
  return base / u2.factor;
}

/// Formats a converted value as the web does: plain up to 8 decimals in the 1e-4..1e12 range, else exponential.
String formatConverted(double r) {
  final a = r.abs();
  if (a >= 1e-4 && a < 1e12) return jsNumber(_toDouble(r.toStringAsFixed(8)));
  return r.toStringAsExponential(6);
}

class _ConverterSection extends StatefulWidget {
  const _ConverterSection({super.key});
  @override
  State<_ConverterSection> createState() => _ConverterSectionState();
}

class _ConverterSectionState extends State<_ConverterSection> {
  void _selectCategory(String cat) {
    if (cat == _CalcMemory.convCategory) return;
    final ks = _convUnits[cat]!.units.keys.toList();
    setState(() {
      _CalcMemory.convCategory = cat;
      _CalcMemory.convFromUnit = ks.isNotEmpty ? ks[0] : '';
      _CalcMemory.convToUnit = ks.length > 1 ? ks[1] : (ks.isNotEmpty ? ks[0] : '');
      _CalcMemory.convValue = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final cat = _CalcMemory.convCategory;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in _convUnits.keys)
              ChoiceChip(
                label: Text(_tr(_convUnits[c]!.nameAr, _convUnits[c]!.nameEn)),
                selected: cat == c,
                onSelected: (_) => _selectCategory(c),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (cat == 'elec')
          const _ElectricPanel()
        else
          _ConverterPanel(key: ValueKey('conv-$cat')),
      ],
    );
  }
}

class _ConverterPanel extends StatefulWidget {
  const _ConverterPanel({super.key});
  @override
  State<_ConverterPanel> createState() => _ConverterPanelState();
}

class _ConverterPanelState extends State<_ConverterPanel> {
  late final TextEditingController _input = TextEditingController(text: _CalcMemory.convValue);
  final TextEditingController _output = TextEditingController();
  String _resultVal = '—';
  String _resultUnit = '';

  @override
  void initState() {
    super.initState();
    _applyConversion(_computeConversion());
  }

  @override
  void dispose() {
    _input.dispose();
    _output.dispose();
    super.dispose();
  }

  /// Port of doConvert (web setupUnitConverter). Returns the output, result value and unit.
  ({String out, String val, String unit}) _computeConversion() {
    final cat = _CalcMemory.convCategory;
    final units = _convUnits[cat]!.units;
    final text = _input.text;
    final v = text.trim().isEmpty ? double.nan : jsParseFloat(text);
    if (text.trim().isEmpty || !v.isFinite) {
      return (out: '', val: '—', unit: '');
    }
    try {
      final r = convertValue(v, cat, _CalcMemory.convFromUnit, _CalcMemory.convToUnit);
      if (!r.isFinite) throw const FormatException('Error');
      final formatted = formatConverted(r);
      _CalcMemory.convValue = text;
      return (out: formatted, val: formatted, unit: units[_CalcMemory.convToUnit]!.name);
    } catch (_) {
      return (out: 'Error', val: 'Error', unit: '');
    }
  }

  void _applyConversion(({String out, String val, String unit}) c) {
    _output.text = c.out;
    _resultVal = c.val;
    _resultUnit = c.unit;
  }

  void _doConvert() {
    final c = _computeConversion();
    setState(() => _applyConversion(c));
  }

  void _swap() {
    setState(() {
      final tmp = _CalcMemory.convFromUnit;
      _CalcMemory.convFromUnit = _CalcMemory.convToUnit;
      _CalcMemory.convToUnit = tmp;
    });
    _input.text = _CalcMemory.convValue;
    _doConvert();
  }

  @override
  Widget build(BuildContext context) {
    final cat = _convUnits[_CalcMemory.convCategory]!;
    final keys = cat.units.keys.toList();
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(_tr('من', 'From'), style: const TextStyle(fontSize: 12)),
                _unitDropdown(keys, _CalcMemory.convFromUnit, cat, (v) {
                  setState(() => _CalcMemory.convFromUnit = v);
                  _doConvert();
                }),
                const SizedBox(height: 8),
                TextField(
                  controller: _input,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: InputDecoration(hintText: _tr('القيمة', 'Value'), isDense: true),
                  onChanged: (_) => _doConvert(),
                ),
              ]),
            ),
            IconButton(
              tooltip: 'Swap',
              onPressed: _swap,
              icon: const Text('⇄', style: TextStyle(fontSize: 20)),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(_tr('إلى', 'To'), style: const TextStyle(fontSize: 12)),
                _unitDropdown(keys, _CalcMemory.convToUnit, cat, (v) {
                  setState(() => _CalcMemory.convToUnit = v);
                  _doConvert();
                }),
                const SizedBox(height: 8),
                TextField(
                  controller: _output,
                  readOnly: true,
                  decoration: const InputDecoration(hintText: '—', isDense: true),
                ),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          Center(
            child: Column(children: [
              Text(_resultVal, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: theme.colorScheme.primary)),
              Text(_resultUnit),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _unitDropdown(List<String> keys, String value, _Category cat, ValueChanged<String> onChanged) {
    return DropdownButton<String>(
      isExpanded: true,
      value: keys.contains(value) ? value : null,
      items: [
        for (final k in keys) DropdownMenuItem(value: k, child: Text(cat.units[k]!.name)),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

/// Port of JS parseFloat: longest numeric prefix, NaN if none.
double jsParseFloat(String raw) {
  final m = RegExp(r'^\s*[+-]?(\d+\.?\d*|\.\d+)(e[+-]?\d+)?', caseSensitive: false).firstMatch(raw);
  if (m == null) return double.nan;
  return _toDouble(m[0]!.trim());
}

class _ElectricPanel extends StatefulWidget {
  const _ElectricPanel();
  @override
  State<_ElectricPanel> createState() => _ElectricPanelState();
}

class _ElectricPanelState extends State<_ElectricPanel> {
  final _v = TextEditingController();
  final _i = TextEditingController();
  final _r = TextEditingController();
  final _p = TextEditingController();
  Widget? _result;

  @override
  void dispose() {
    _v.dispose();
    _i.dispose();
    _r.dispose();
    _p.dispose();
    super.dispose();
  }

  void _reset() {
    setState(() {
      _v.clear();
      _i.clear();
      _r.clear();
      _p.clear();
      _result = null;
    });
  }

  Widget _note(String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
    );
  }

  String get _msgNan => _tr('يرجى إدخال أرقام صحيحة', 'Please enter valid numbers');

  /// Port of the web calc onclick (setupElectricCalc).
  void _calculate() {
    final raw = {'v': _v.text, 'i': _i.text, 'r': _r.text, 'p': _p.text};
    final vals = <String, double?>{};
    for (final key in raw.keys) {
      final text = raw[key]!.trim();
      if (text.isEmpty) {
        vals[key] = null;
        continue;
      }
      final n = jsParseNumber(text);
      if (!n.isFinite || n < 0) {
        setState(() => _result = _note(_msgNan, Theme.of(context).colorScheme.error));
        return;
      }
      vals[key] = n;
    }
    final filled = vals.values.where((x) => x != null).length;
    if (filled != 2) {
      setState(() => _result = _note(_tr('أدخل قيمتين بالضبط لحساب الباقي', 'Enter exactly two values to calculate the rest'), Colors.orange));
      return;
    }
    try {
      double? v = vals['v'];
      double? i = vals['i'];
      double? r = vals['r'];
      double? p = vals['p'];
      final result = <String, double>{};
      if (v != null && i != null) {
        if (i == 0) throw const FormatException('Zero current');
        r = v / i;
        p = v * i;
        result['r'] = r;
        result['p'] = p;
      } else if (v != null && r != null) {
        if (r == 0) throw const FormatException('Zero resistance');
        i = v / r;
        p = v * i;
        result['i'] = i;
        result['p'] = p;
      } else if (v != null && p != null) {
        if (v == 0) throw const FormatException('Zero voltage');
        i = p / v;
        r = v / i;
        result['i'] = i;
        result['r'] = r;
      } else if (i != null && r != null) {
        v = i * r;
        p = v * i;
        result['v'] = v;
        result['p'] = p;
      } else if (i != null && p != null) {
        if (i == 0) throw const FormatException('Zero current');
        v = p / i;
        r = v / i;
        result['v'] = v;
        result['r'] = r;
      } else if (r != null && p != null) {
        if (r == 0) throw const FormatException('Zero resistance');
        v = _dartSqrt(p * r);
        i = v / r;
        result['v'] = v;
        result['i'] = i;
      }
      final all = <String, double?>{
        'v': result['v'] ?? v,
        'i': result['i'] ?? i,
        'r': result['r'] ?? r,
        'p': result['p'] ?? p,
      };
      for (final x in all.values) {
        if (x != null && (!x.isFinite || x < 0)) throw const FormatException('Invalid result');
      }
      // Write back the computed values, rounded to 8 significant digits as on the web.
      if (result['v'] != null) _v.text = jsNumber(_toDouble(result['v']!.toStringAsPrecision(8)));
      if (result['i'] != null) _i.text = jsNumber(_toDouble(result['i']!.toStringAsPrecision(8)));
      if (result['r'] != null) _r.text = jsNumber(_toDouble(result['r']!.toStringAsPrecision(8)));
      if (result['p'] != null) _p.text = jsNumber(_toDouble(result['p']!.toStringAsPrecision(8)));

      String display(double? x) => x == null ? '—' : jsNumber(_toDouble(x.toStringAsPrecision(6)));
      setState(() => _result = _resultBox(
            display(all['v']),
            display(all['i']),
            display(all['r']),
            display(all['p']),
          ));
    } catch (_) {
      setState(() => _result = _note(_msgNan, Theme.of(context).colorScheme.error));
    }
  }

  Widget _resultBox(String v, String i, String r, String p) {
    final theme = Theme.of(context);
    Widget item(String value, String label) => Expanded(
          child: Column(children: [
            Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: theme.colorScheme.primary)),
            Text(label, style: const TextStyle(fontSize: 12)),
          ]),
        );
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(children: [
        Text(_tr('النتائج', 'Results'), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Row(children: [item(v, _tr('الجهد (V)', 'Voltage (V)')), item(i, _tr('التيار (I)', 'Current (I)'))]),
        const SizedBox(height: 8),
        Row(children: [item(r, _tr('المقاومة (R)', 'Resistance (R)')), item(p, _tr('القدرة (P)', 'Power (P)'))]),
        const SizedBox(height: 8),
        Text(
          _tr('ملاحظة: الوحدات الكهربائية الأربع مرتبطة بمعادلات وليست تحويلاً مباشراً', 'Note: The 4 electrical units are related by formulas, not direct conversion'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant),
        ),
      ]),
    );
  }

  Widget _field(TextEditingController c, String label, String unit) {
    return TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
      decoration: InputDecoration(labelText: label, suffixText: unit, hintText: '—', isDense: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_tr('حاسبة الكهرباء', 'Electrical Calculator'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
          _tr(
            'أدخل أي قيمتين معروفتين لحساب الباقي باستخدام قانون أوم وقانون القدرة:',
            "Enter any two known values to calculate the other two using Ohm's law and power law:",
          ),
          style: TextStyle(fontSize: 12.5, color: theme.colorScheme.onSurfaceVariant, height: 1.6),
        ),
        const SizedBox(height: 12),
        _field(_v, _tr('الجهد (V)', 'Voltage (V)'), _tr('فولت', 'Volt')),
        const SizedBox(height: 8),
        _field(_i, _tr('التيار (I)', 'Current (I)'), _tr('أمبير', 'Ampere')),
        const SizedBox(height: 8),
        _field(_r, _tr('المقاومة (R)', 'Resistance (R)'), _tr('أوم', 'Ohm')),
        const SizedBox(height: 8),
        _field(_p, _tr('القدرة (P)', 'Power (P)'), _tr('واط', 'Watt')),
        const SizedBox(height: 10),
        Text(
          _tr('اترك حقلين فارغين واملأ الحقلين الآخرين. المعادلة: V = I×R، P = V×I', 'Leave two fields filled and clear the others. Formula: V = I×R, P = V×I'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: theme.colorScheme.onSurfaceVariant, height: 1.6),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            flex: 1,
            child: OutlinedButton(onPressed: _reset, child: Text(_tr('إعادة تعيين', 'Reset'))),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: FilledButton(onPressed: _calculate, child: Text(_tr('احسب', 'Calculate'))),
          ),
        ]),
        if (_result != null) _result!,
      ],
    );
  }
}
