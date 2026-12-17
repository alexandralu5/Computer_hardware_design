"""Movement, collision, victory and pixels come from Verilog running maze.asm."""
import os
import random
from pathlib import Path
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ClockCycles

ROUTE = "dssassdddsssddwdds"
KEYS = dict(w=1,a=2,s=4,d=8)


async def ready(dut, busy=False):
    for _ in range(300):
        await FallingEdge(dut.clk)
        if (int(dut.led.value) == 0) == busy:
            return
    raise TimeoutError("No LED handshake")


async def reset(dut):
    dut.keys.value = 0
    dut.dip.value = 0
    dut.rst.value = 1
    await ClockCycles(dut.clk, 3)
    await FallingEdge(dut.clk)
    dut.rst.value = 0
    await ready(dut)


async def step(dut, key):
    dut.keys.value = KEYS[key]
    await ready(dut, True)
    dut.keys.value = 0
    await ready(dut)


async def stress(dut):
    rows = [int(s,2) for s in Path("images/maze.map").read_text().splitlines()]
    rng = random.Random(9)
    def wall(x,y):
        return not (0 <= x < 8 and 0 <= y < 8) or rows[y] >> x & 1
    wins = 0
    for sequence in ("".join(rng.choices("wasd",k=5000)), ROUTE):
        await reset(dut)
        x = y = 0
        for key in sequence:
            if (x,y) == (7,7):
                await reset(dut)
                x = y = 0
            dx,dy = dict(w=(0,-1),a=(-1,0),s=(0,1),d=(1,0))[key]
            if not wall(x+dx,y+dy):
                x,y = x+dx,y+dy
            await step(dut,key)
            expected = 1 << (8*y+x)
            for j in range(max(y-1,0),min(y+2,8)):
                for i in range(max(x-1,0),min(x+2,8)):
                    if wall(i,j):
                        expected |= 1 << (8*j+i)
            assert int(dut.video.value) == expected, (x,y,key)
            assert int(dut.cpu.rf.r[2].value) == 16*y+x
            assert int(dut.led.value) == 1+int((x,y)==(7,7))
            wins += (x,y)==(7,7)
    assert (x,y)==(7,7)
    msg = f"PASS 5000 random inputs + {len(ROUTE)} route steps, wins={wins}"
    Path("results/stress.log").write_text(msg+chr(10))
    print(msg)


def control(pg, event):
    """Translate arrows or physical WASD/R keys regardless of keyboard layout."""
    arrows = {pg.K_UP:"w", pg.K_LEFT:"a", pg.K_DOWN:"s", pg.K_RIGHT:"d"}
    if event.key in arrows:
        return arrows[event.key]
    physical = {pg.KSCAN_W:"w", pg.KSCAN_A:"a", pg.KSCAN_S:"s",
                pg.KSCAN_D:"d", pg.KSCAN_R:"r"}
    key = physical.get(getattr(event, "scancode", None))
    if key:
        return key
    return dict(zip(map(ord, "wasdrцфывк"), "wasdrwasdr")).get(event.key)


async def window(dut, smoke):
    import pygame as pg
    pg.display.init()
    pg.font.init()
    screen = pg.display.set_mode((512,620))
    pg.display.set_caption("Maze Escape  /  SoC 09")
    title = pg.font.Font(None,42)
    small = pg.font.Font(None,25)
    clock = pg.time.Clock()
    await reset(dut)
    script = iter(ROUTE)
    turn = 0
    while True:
        if smoke:
            key = next(script,None)
            if key is None:
                assert int(dut.led.value)==2
                pg.image.save(screen,"results/finish.png")
                break
            pg.event.post(pg.event.Event(pg.KEYDOWN,key=ord(key)))
        for event in pg.event.get():
            if event.type==pg.QUIT or (event.type==pg.KEYDOWN and event.key==pg.K_ESCAPE):
                pg.quit()
                return
            if event.type==pg.KEYDOWN:
                action = control(pg, event)
                if action == "r":
                    await reset(dut)
                elif action in KEYS and int(dut.led.value)==1:
                    await step(dut,action)
        pixels = int(dut.video.value)
        pos = int(dut.cpu.rf.r[2].value)
        won = int(dut.led.value)==2
        screen.fill("#0a1221")
        screen.blit(title.render("Exit reached!" if won else "Maze Escape",True,"#f0f6ff"),(28,24))
        screen.blit(small.render("SOC  /  09",True,"#6ee7cf"),(396,32))
        for i in range(64):
            box = pg.Rect(26+58*(i%8),88+58*(i//8),54,54)
            player = (i%8+16*(i//8)==pos)
            lit = pixels>>i & 1
            color = "#6ee7cf" if player and lit else "#f5b566" if lit else "#1b2b44"
            pg.draw.rect(screen,color,box,border_radius=9)
        screen.blit(small.render("WASD / Arrows   Move     R   Restart     Esc   Quit",True,"#d4e0fa"),(28,574))
        pg.display.flip()
        if smoke:
            turn += 1
            if turn in (1,9):
                pg.image.save(screen,f"results/step{turn}.png")
        clock.tick(60)
    pg.quit()


@cocotb.test()
async def game(dut):
    cocotb.start_soon(Clock(dut.clk,10,unit="ns").start())
    mode = os.environ["GAME_MODE"]
    if mode=="stress":
        await stress(dut)
    else:
        await window(dut, mode=="smoke")
