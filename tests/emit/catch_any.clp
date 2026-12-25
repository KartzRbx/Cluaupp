def NotFound { string Message }
def Other { string Message }
void Try(number n) {
    try {
        if (n == 0) { report(NotFound { Message = "x" }) }
        if (n == 1) { report("texto") }
        report(Other { Message = "y" })
    } catch (Other e) {
        post("outro " .: e.Message)
    } catch (any e) {
        post(e:is<NotFound>)
    }
}
Try(0)
Try(1)
Try(2)
