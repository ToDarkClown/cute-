# 稻草系列材质精修 2026-12-17

原创矢量素材，源模板是 tools/build_s5_scene_shop.py 中的 straw_cart 和 straw_basket。只改下列两个已有运行时文件；同名旧版原字节保存在本目录供回查。商品 ID、颜色家族、图面尺寸及动作锚点未改变。无第三方素材。

- `assets/garden_guard_s5_scene_shop/scene_cart_straw.svg`
  - 旧 SHA-256: `b1ff7a69652ebb9450b56cb62fddc0ea65e28f5c570c5a572cdf05acfd2f5002`
  - 新 SHA-256: `81d7db323fec3467bcb1209fd71e8ca6f9e37d8d28f9cd1330e441140025b111`
- `assets/garden_guard_s5_scene_shop/scene_basket_straw.svg`
  - 旧 SHA-256: `3f16bda1b97747bf4b8cb124a17bafb07e5c9a31bd91c6bca824c38dc6b63aac`
  - 新 SHA-256: `d540c8a939b5cd067d6cc0ebab809745095a70704a0c9d187ddfb7acec539ec1`

导入旁车只提高这两项 SVG 的纹理采样倍率（3×，开启 mipmaps），让高倍率商城试穿更清晰，俯视战场大小不变。

## 同系列余下六件

保留原配色与徽记：苔绿叶片、溪蓝水滴、莓红果实。三辆车一同校正轮子接地；三件筐保留原有上提梁、筐口和底座接触。供应、价格、着色状态及版本读取不变。

- assets/garden_guard_s5_scene_shop/scene_cart_moss.svg
  - 旧 SHA-256: d3e97713ff31fbe73d1d343396102e803b0ea738de118504df421be7ca6265d0
  - 新 SHA-256: 3e403bde1e3346db626996a59af690349e25d0f2344b7ef79258bf36aadfc193
- assets/garden_guard_s5_scene_shop/scene_cart_river.svg
  - 旧 SHA-256: 4af7167e0b4b57d31ef278ce1ae6a1f1a2998e72e25ae2cbe6189745928b0b6e
  - 新 SHA-256: 0ba41c5f36d7f546f34a796c1ab77e061d9882d9ad4ccd69e9e849f306a5d486
- assets/garden_guard_s5_scene_shop/scene_cart_berry.svg
  - 旧 SHA-256: 7b55cefccf0633946168d94895ad37501146081da3bb28e89a5a935b66f65097
  - 新 SHA-256: 8f0b33b33df9659bb7268503b52b042a20d9b28faeeba2bf70236f79836adbe2
- assets/garden_guard_s5_scene_shop/scene_basket_moss.svg
  - 旧 SHA-256: c85dc4cf418b460bf9ba13f1f136b5292099c410842d7a7b743367d50761220c
  - 新 SHA-256: 4da9ad2828b0dbccbbe6ce4cb87c2912fc4939778c3a6780cd7210acdfb539fd
- assets/garden_guard_s5_scene_shop/scene_basket_river.svg
  - 旧 SHA-256: d9f0ec871361f5c2bbd440a9b7310ffe82f1060c3f1cb1d8899bd2fa6c1a840b
  - 新 SHA-256: 8ee5a0a516e1fed29048b535a2a4e92fbee059c3af0f1a86fb40b68cef1a340e
- assets/garden_guard_s5_scene_shop/scene_basket_berry.svg
  - 旧 SHA-256: 7151a8298da672eb66064cd9061ce4bb24c5e63ddf71850a85780dc0efa9468e
  - 新 SHA-256: 6c184b03267355746e50a386170aeaff7f7d3fbd3499f07ccb21f11f1e859019
