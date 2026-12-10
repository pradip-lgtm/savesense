// engine.dart — a tiny autograd engine: every number remembers how it was made,
// and backward() finds how much the final result depends on each of them (the gradient).
// Same design as brain/engine.py (the Python version the author wrote while learning).

class Value {
  double data;
  double grad = 0.0;
  final List<Value> _prev;
  void Function() _backward = () {};

  Value(this.data, [List<Value>? prev]) : _prev = prev ?? const [];

  static Value _wrap(Object o) => o is Value ? o : Value((o as num).toDouble());

  Value operator +(Object other) {
    final o = _wrap(other);
    final out = Value(data + o.data, [this, o]);
    out._backward = () {
      grad += out.grad;
      o.grad += out.grad;
    };
    return out;
  }

  Value operator *(Object other) {
    final o = _wrap(other);
    final out = Value(data * o.data, [this, o]);
    out._backward = () {
      grad += o.data * out.grad;
      o.grad += data * out.grad;
    };
    return out;
  }

  Value operator -() => this * -1.0;

  Value operator -(Object other) => this + (-_wrap(other));

  Value relu() {
    final out = Value(data > 0 ? data : 0.0, [this]);
    out._backward = () {
      grad += (data > 0 ? 1.0 : 0.0) * out.grad;
    };
    return out;
  }

  void backward() {
    final order = <Value>[];
    final seen = <Value>{};
    void visit(Value n) {
      if (seen.contains(n)) return;
      seen.add(n);
      for (final p in n._prev) {
        visit(p);
      }
      order.add(n);
    }

    visit(this);
    grad = 1.0;
    for (final n in order.reversed) {
      n._backward();
    }
  }

  @override
  String toString() => 'Value(data=$data, grad=$grad)';
}
