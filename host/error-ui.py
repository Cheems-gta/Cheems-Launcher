"""Exercise an expired handoff on the disposable emulator without launching a game."""
from pathlib import Path
import runpy
ui = runpy.run_path(str(Path(__file__).with_name('independent-test.py')))
adb, click, capture, wait_ui = [ui[k] for k in ('adb','click','capture','wait_ui')]
pkg = ui['pkg']
assert adb("getprop","ro.kernel.qemu") == "1"
def history():
    wait_ui("选择版本")
    assert click("设置")
    wait_ui("报错记录")
    assert click("报错记录")
try:
    # The isolated activity is non-exported. Only the rooted test emulator starts it
    # without a handoff, intentionally triggering its built-in safe error path.
    adb("am","start","-W","-n",pkg+"/win.cheems.independent.GameActivity")
    wait_ui("游戏会话已失效")
    capture("session-error")
    assert click("关闭")
    adb("am","force-stop",pkg)
    adb("am","start","-W","-n",pkg+"/win.cheems.independent.CheemsActivity")
    history()
    wait_ui("游戏会话已失效")
    capture("history")
    assert click("游戏会话已失效")
    wait_ui("复制记录")
    capture("detail")
    assert click("复制记录")
    wait_ui("清空")
    assert click("清空")
    wait_ui("确认清空")
    capture("confirm")
    assert click("取消")
    wait_ui("游戏会话已失效")
    assert click("清空")
    wait_ui("确认清空")
    assert click("确认清空")
    wait_ui("暂无报错记录")
    adb("am","force-stop",pkg)
    adb("am","start","-W","-n",pkg+"/win.cheems.independent.CheemsActivity")
    history()
    wait_ui("暂无报错记录")
    capture("empty")
    print("Verified history across two restarts, copy control, cancellation and clearing",flush=True)
finally:
    capture("history-last")
