!client
Part part = Part {}
bool ready = true
part.Touched.Connect(func(hit) { post("a") }) << expect: cada parâmetro tem um tipo
