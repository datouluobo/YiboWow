# 图标资源验证

日期：2026-12-26（Manifest 首版 2026-10-14）。

- 20套资源（其中 5 套由各自设计目录的 export-final.cjs 导出：YiboNPCInteract、YiboLegacy、YiboRoster、YiboTransmog、YiboUI）；260个尺寸PNG/TGA检查通过：尺寸、RGBA和透明边缘。
- 37个当前TOC图标指向128px新版TGA；20个加载提示/过渡TOC按约定不带图标。
- 17份README的本地图片链接有效（无README的插件跳过）。
- 57处新版Lua纹理引用均能解析到文件；33个相关Lua文件语法通过。
- 当前资源统一位于各插件Media根目录，正式引用使用稳定文件名；历史版本位于Media/v1、v2等目录。
- 临时探针默认不覆盖正式图标；探针烟雾检查单独运行。
- 客户端正式路径的插件列表、入口与页面视觉复核待重载/重启游戏后完成。
