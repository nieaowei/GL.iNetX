# GL.iNetX for Windows (WinUI 3)

本目录预留用于使用 **C# / WinUI 3 (Windows App SDK)** 复刻 GL.iNetX macOS 原生客户端。

## 参考资源

- 路由器 API 规范：[`../API_SPEC.md`](../API_SPEC.md)
- MT3600BE 原生 WebUI 源码：[`../sources/mt3600be`](../sources/mt3600be)
- macOS SwiftUI 客户端实现：[`../macos/GL.iNetX`](../macos/GL.iNetX)

## 建议目录结构

```text
windows/
├── GL.iNetX.sln
├── GL.iNetX/              # WinUI 3 主应用项目 (.csproj)
│   ├── Core/              # RPC 客户端、加密认证、模型与凭据存储
│   ├── ViewModels/        # MVVM 状态管理
│   ├── Views/             # 导航壳、通用组件与各功能模块页面
│   └── Assets/            # 图标与静态资源
└── GL.iNetX.Tests/        # 单元测试与合约测试项目
```
