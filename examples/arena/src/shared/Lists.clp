<< Buscas em listas que o jogo todo usa.
!as Lists

export template<typename T> optional<T> First(array<T> list, func<T, bool> test) {
    for (T item in list) {
        if (test(item)) {
            return item
        }
    }
    return null
}

export template<typename T> array<T> Where(array<T> list, func<T, bool> test) {
    array<T> found = {}
    for (T item in list) {
        if (test(item)) {
            push(found, item)
        }
    }
    return found
}

<< O item de maior nota; null numa lista vazia.
export template<typename T> optional<T> Best(array<T> list, func<T, float> score) {
    optional<T> best = null
    float top = 0.0
    for (T item in list) {
        float now = score(item)
        if (best == null or now > top) {
            best = item
            top = now
        }
    }
    return best
}
