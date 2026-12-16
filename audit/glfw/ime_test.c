/* Run against the patched GLFW Null platform on a Linux test host. */
#define GLFW_INCLUDE_NONE
#include <GLFW/glfw3.h>
#include <assert.h>
#include <stdio.h>
typedef void (*Preedit)(GLFWwindow*, int, unsigned int*, int, int*, int, int);
typedef void (*Candidates)(GLFWwindow*, int, int, int, int);
typedef void (*Status)(GLFWwindow*);
extern Preedit glfwSetPreeditCallback(GLFWwindow*, Preedit);
extern Candidates glfwSetPreeditCandidateCallback(GLFWwindow*, Candidates);
extern Status glfwSetIMEStatusCallback(GLFWwindow*, Status);
extern void glfwGetPreeditCursorRectangle(GLFWwindow*, int*, int*, int*, int*);
extern void glfwSetPreeditCursorRectangle(GLFWwindow*, int, int, int, int);
extern void glfwResetPreeditText(GLFWwindow*);
extern const unsigned int *glfwGetPreeditCandidate(GLFWwindow*, int, int*);
static int changes;
static void changed(GLFWwindow *w) { assert(w); changes++; }
static void editing(GLFWwindow *w, int n, unsigned int *s, int b, int *sizes, int f, int c) {}
static void candidates(GLFWwindow *w, int count, int current, int start, int size) {}
int main(void) {
    glfwInitHint(GLFW_PLATFORM, GLFW_PLATFORM_NULL);
    glfwInitHint(0x50004, GLFW_FALSE);
    assert(glfwInit());
    glfwWindowHint(GLFW_CLIENT_API, GLFW_NO_API);
    glfwWindowHint(0x20010, GLFW_TRUE);
    for (int i = 0; i < 2; ++i) {
        GLFWwindow *w = glfwCreateWindow(320, 180, "input", NULL, NULL);
        assert(w && !glfwGetInputMode(w, 0x33007));
        assert(!glfwSetPreeditCallback(w, editing));
        assert(!glfwSetPreeditCandidateCallback(w, candidates));
        assert(!glfwSetIMEStatusCallback(w, changed));
        glfwSetInputMode(w, 0x33007, GLFW_TRUE);
        glfwSetInputMode(w, 0x33007, GLFW_TRUE);
        assert(glfwGetInputMode(w, 0x33007) && changes == i * 2 + 1);
        int x, y, width, height, count = -1;
        glfwSetPreeditCursorRectangle(w, 10, 20, 30, 40);
        glfwGetPreeditCursorRectangle(w, &x, &y, &width, &height);
        assert(x == 10 && y == 20 && width == 30 && height == 40);
        glfwResetPreeditText(w);
        assert(!glfwGetPreeditCandidate(w, 0, &count) && count == 0);
        glfwSetInputMode(w, 0x33007, GLFW_FALSE);
        assert(changes == i * 2 + 2);
        assert(glfwSetIMEStatusCallback(w, NULL) == changed);
        assert(glfwSetPreeditCandidateCallback(w, NULL) == candidates);
        assert(glfwSetPreeditCallback(w, NULL) == editing);
        assert(glfwGetError(NULL) == GLFW_NO_ERROR);
        glfwDestroyWindow(w);
    }
    glfwTerminate();
    puts("GLFW IME callback, mode, rectangle, candidate and re-creation checks passed");
}
