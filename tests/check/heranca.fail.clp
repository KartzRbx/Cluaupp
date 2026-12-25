<< Uma volta na herança para antes de gerar: o gerador seguiria nela para sempre.
def Loop : Knot { }                                << expect: Loop herda dele mesmo
def Knot : Loop { }
def Alone : Alone { }                              << expect: Alone herda dele mesmo
def Child : Loop { }
