<< As formas do Luau moderno que a saída usa.
link @clpp.math as Math

enum class Shape {
    Circle(float radius),
    Square(float side),
    Empty
}

value def Vec {
    float X
    float Y

    Vec operator +(Vec other) {
        return Vec { X = @X + other.X, Y = @Y + other.Y }
    }
}

float Area(Shape shape) {
    match (shape) {
        Shape::Circle(r) => return Math.pi * r * r
        Shape::Square(s) => return s * s
        Shape::Empty => return 0.0
    }
    return 0.0
}

template<typename T> T Pick(bool first, T a, T b) {
    return first ? a : b
}

string Safe(number divisor) {
    try {
        return `result ${100 / divisor}`
    } catch (e) {
        return "error: " .: e
    }
}

func<number> Counter() {
    number count = 0
    return func() -> number {
        count += 1
        return count
    }
}

Vec sum = Vec { X = 1.0, Y = 2.0 } + Vec { X = 0.5, Y = 0.5 }
post(sum.X .: ", " .: sum.Y)
post(Area(Shape::Square(3.0)))
post(Pick(true, "a", "b") .: Safe(0))
array<string> names = { "Ada", "Bob" }
for (string name in names) {
    guard (name != "Bob") else {
        continue
    }
    post(name)
}
post(Counter()())
