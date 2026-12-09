"""Send keyboard input to the FPGA and play its sound events on the computer."""

import argparse
from pathlib import Path
import time

import pygame
import serial
from serial.tools import list_ports


KEY_BITS = {
    pygame.K_LEFT: 1,
    pygame.K_RIGHT: 2,
    pygame.K_DOWN: 4,
    pygame.K_UP: 8,
    pygame.K_RETURN: 16,
    pygame.K_z: 32,
}
FRAME_SECONDS = 0.025
STATUS_TIMEOUT = 0.5


class GameAudio:
    def __init__(self, directory):
        self.state = 0
        self.enemy_count = None
        self.bgm_started = False
        pygame.mixer.music.load(str(directory / "bgm.wav"))
        self.clear = pygame.mixer.Sound(str(directory / "clear.wav"))
        self.death = pygame.mixer.Sound(str(directory / "player-death.wav"))
        self.enemy = pygame.mixer.Sound(str(directory / "enemy-defeat.wav"))
        self.result_channel = pygame.mixer.Channel(0)
        self.enemy_channel = pygame.mixer.Channel(1)

    def set_state(self, state):
        if state == self.state:
            return
        self.state = state
        self.result_channel.stop()
        if state == 0:
            pygame.mixer.music.stop()
            self.bgm_started = False
            self.enemy_channel.stop()
        elif state == 1:
            if self.bgm_started:
                pygame.mixer.music.unpause()
            else:
                pygame.mixer.music.play(loops=-1)
                self.bgm_started = True
        else:
            pygame.mixer.music.pause()
            self.result_channel.play(self.clear if state == 2 else self.death)

    def count_enemy_defeats(self, count):
        if self.enemy_count is not None and self.enemy_count != count and self.state:
            self.enemy_channel.play(self.enemy)
        self.enemy_count = count


def control_loop(connection, audio):
    screen = pygame.display.set_mode((510, 126))
    pygame.display.set_caption(f"Super Nailong Bros - {connection.port}")
    font = pygame.font.Font(None, 24)
    screen.fill((28, 46, 58))
    lines = (
        "Keep this window focused while playing.",
        "Left / Right: move     Up: jump     Down: crouch / pipe",
        "Z: attack     Enter: restart     Esc: quit",
    )
    for index, line in enumerate(lines):
        screen.blit(font.render(line, True, (244, 248, 250)), (16, 16 + 28 * index))
    pygame.display.flip()

    held = 0
    last_tx = last_status = time.monotonic()
    interval = pygame.time.Clock()
    while True:
        for event in pygame.event.get():
            if event.type == pygame.QUIT or (
                event.type == pygame.KEYDOWN and event.key == pygame.K_ESCAPE
            ):
                return

            before = held
            if event.type == pygame.WINDOWFOCUSLOST:
                held = 0
            elif event.type == pygame.KEYDOWN and pygame.key.get_focused():
                held |= KEY_BITS.get(event.key, 0)
            elif event.type == pygame.KEYUP:
                held &= ~KEY_BITS.get(event.key, 0)
            if held != before:
                connection.write(bytes([0x80 | held]))
                last_tx = time.monotonic()

        now = time.monotonic()
        if now - last_tx >= FRAME_SECONDS:
            connection.write(bytes([0x80 | held]))
            last_tx = now
        for reply in connection.read(connection.in_waiting):
            if 0xE0 <= reply <= 0xE3:
                audio.set_state(reply - 0xE0)
                last_status = now
            elif 0xD0 <= reply <= 0xDF:
                audio.count_enemy_defeats(reply & 0x0F)
        if now - last_status > STATUS_TIMEOUT:
            audio.set_state(0)
            audio.enemy_count = None
        interval.tick(120)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--list", action="store_true", help="List available serial ports")
    mode.add_argument("--port", help="FPGA's USB-UART port")
    args = parser.parse_args()
    if args.list:
        for port in sorted(list_ports.comports()):
            print(f"{port.device}\t{port.description}\t{port.hwid}")
        return

    try:
        pygame.display.init()
        pygame.font.init()
        pygame.mixer.init()
        audio = GameAudio(Path(__file__).resolve().parent)
        with serial.Serial(args.port, 115200, timeout=0, write_timeout=0.2) as connection:
            try:
                connection.write(b"\x80")
                control_loop(connection, audio)
            finally:
                if connection.is_open:
                    try:
                        connection.write(b"\x80")
                    except serial.SerialException:
                        pass
    except (OSError, pygame.error) as error:
        parser.exit(1, f"{error}\n")
    finally:
        pygame.quit()


if __name__ == "__main__":
    main()
