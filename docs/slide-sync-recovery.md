# PPT 资源失败后的同步恢复

本次内嵌 Bridge `3b2290de334398083d9d9c161581f2d15369ba41`，使用正式版 `@netless/app-slide@0.2.112`。资源目录和 `carrot.yml` 使用同一提交。

## 监听资源失败

通过 `setSlideDelegate:` 注册 `WhiteSlideDelegate`，实现带上下文的可选回调：

```objective-c
- (void)onSlideResourceMaxRetries:(NSString *)url
                           error:(NSError *)error
                           appId:(NSString *)appId
                         slideId:(NSString *)slideId
                       pageIndex:(NSNumber *)pageIndex
                       isPreload:(NSNumber *)isPreload {
    if (!isPreload || isPreload.boolValue || !appId.length || !slideId.length) return;
    // 业务展示提示，保存同一次通知的 appId 和 slideId。
}
```

- `appId` 是课件窗口 ID，与白板应用的 App Identifier 不同；`slideId` 是该窗口内的 Slide 实例 ID。
- `pageIndex` 从 1 开始；缺失或不关联页面时为 `nil`。
- `isPreload=@YES` 表示预加载失败，`@NO` 表示前台加载失败；缺失时为 `nil`。
- 新方法未实现时，SDK 回退到原来的 `onSlideResourceMaxRetries:error:`。
- `error.localizedDescription` 是错误消息，`NSDebugDescriptionErrorKey` 保存可用的 JS 堆栈。

## 从业务提示框恢复

提示框由业务提供。在用户确认按钮的回调中，使用原 `WhiteRoom` 和同一次失败通知的两个 ID：

```objective-c
[room recoverSlideSync:appId
              slideId:slideId
    completionHandler:^(NSError *error) {
    if (!error) {
        // 本次恢复完成。
        return;
    }
    NSString *code = error.userInfo[WhiteSlideSyncRecoveryErrorCodeKey];
    // 根据 Bridge 字符串错误码更新提示或稍后重试。
}];
```

恢复可在失败通知返回以后发起。恢复期间的新翻页由 Slide 同步流程处理，学生保持只读。

| 字符串错误码 | 业务处理 |
| --- | --- |
| `SLIDE_SYNC_RECOVERY_NOT_READY` | 房间、窗口或 Slide 尚未完成初始化。等待就绪后由业务再次请求；SDK 不自动补发。 |
| `SLIDE_SYNC_RECOVERY_INSTANCE_INVALIDATED` | 原窗口、Slide 或初始化已失效，结束该实例的恢复提示。 |
| `SLIDE_SYNC_RECOVERY_CANCELLED` | 恢复被更新的目标取代，后续翻页由同步流程处理。 |
| `RESOURCE_ERROR` | 恢复过程中的资源再次失败，业务可继续提供手动恢复。 |

Native 参数或生命周期错误也可能返回 `NSError`；字符串错误码可用时从 `WhiteSlideSyncRecoveryErrorCodeKey` 读取。

## 验证记录

2026-12-11 在本地 iPhone 16 Pro 上通过两个原生用例：延迟恢复第 4 页；补渲请求挂起时老师翻至第 5/6 页，旧恢复返回 `CANCELLED`，学生最终显示第 6 页。真实截图已核对，设备内 13 个 Bridge 文件通过 Native bundle SHA-256 探针对齐。

测试采用 PR 的生产 Objective-C 源码，QA 包只适配 Demo 控制入口、资源哈希与签名。签名 build 4、四个 Foundation 检查及完整覆盖边界见 [验收记录](validation/slide-sync-recovery-3b2290d.json)。
