# Super Nailong Bros FPGA

一款在 **Digilent Nexys4 DDR** 上运行的像素风横版平台游戏，也是我们的计算机组成原理硬件综合设计实验。按下方向键，奶龙从封面出发，越过敌人和陷阱，在关底救出伙伴。

![二阶段奶龙的待机、奔跑和跳跃动作帧](rescue/nailong-stage2-frames.png)

## 游戏内容

- **三阶段成长**。从奶蛋出发，拾取牛奶瓶后变成二阶段奶龙，接着拾取蓝气泡解锁第三阶段的远程攻击。
- **卷轴闯关**。起步和刹车有惯性，长按跳得更高。玩家可以踩敌人、踢走桶壳、顶砖、收集奶蛋，还能从特定管道进入地下室。
- **逐帧像素动画**。角色有奔跑、跳跃和攻击动作。关卡包含敌人被踩扁或被气泡击中的表现，以及营救和大笑结尾。

## 游戏怎样在 FPGA 上运行

游戏逻辑和画面由 Artix-7 FPGA 上的 Verilog 电路完成。游戏状态机在每个视频帧更新角色位置、碰撞、敌人和分数。VGA 模块按扫描位置查询图块和精灵贴图，输出 **640×480** 画面。电脑通过 USB-UART 发送按键，并根据板子回传的状态播放音乐和音效。

```mermaid
flowchart LR
    PC["电脑：键盘和音效"] -->|"USB-UART 按键"| UART["串口译码"]
    UART -->|"按键位图"| Game["游戏状态机"]
    Game -->|"角色、地图状态和分数"| VGA["VGA 像素渲染"]
    VGA -->|"帧更新脉冲"| Game
    VGA -->|"640×480"| Display["VGA 显示器"]
    Game -->|"音效状态"| UART
    UART -->|"USB-UART 回包"| PC
```

| 组件 | 代码入口 |
| --- | --- |
| FPGA 顶层和时钟 | [`dragon.v`](rescue/dragon.v) |
| 角色与敌人、碰撞、关卡规则 | [`dragon_game.v`](rescue/dragon_game.v)、[`dragon_map.vh`](rescue/dragon_map.vh) |
| VGA 扫描、图层合成与精灵 | [`dragon_video.v`](rescue/dragon_video.v) |
| USB-UART 输入和音效回包 | [`dragon_pc_input.v`](rescue/dragon_pc_input.v) |
| 电脑端键盘和音效 | [Windows 客户端](rescue/play_pc.ps1)、[Python 客户端](rescue/play_pc.py) |

## 上板体验

仓库提供适用于 **Nexys4 DDR（XC7A100T-CSG324-1）** 的预构建位流。通过 USB-JTAG 加载后，用 VGA 查看游戏画面，再打开电脑上的控制窗口。指南提供 Windows 和 macOS 上板步骤，以及仿真和重新构建命令。[部署与开发指南](DEVELOPMENT.md) · [预构建位流](bitstreams/nexys4ddr-game.bit)

**← / →** 移动并从封面开始，**↑** 跳跃，**↓** 下蹲或进管道，**Z** 在第三阶段攻击，**Enter** 重开。
