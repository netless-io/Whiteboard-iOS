# PPT 资源失败后的同步恢复

内嵌 Bridge `1731d818d13430e27b30e1fbd0681b90302ce4f6`，使用 `@netless/app-slide@0.2.113`。资源目录和 `carrot.yml` 对应同一提交。

## 监听本端渲染进度

入房前通过`setSlideDelegate:` 注册 `WhiteSlideDelegate`，以便收到首屏通知。`onSlideRenderStart` 和 `onSlideRenderEnd` 依次传入窗口 ID `appId` 和从 1 开始的页码 `pageIndex`。开始时可启动加载计时，成功完成时按窗口和页码收起提示。

渲染失败时可能没有完成通知，请一并处理 `onSlideError`。实现 `onSlideError:errorMessage:slideId:slideIndex:appId:` 可以读取错误窗口，无法确定时为 `nil`。同时实现新旧方法时只调用新方法。恢复仍使用资源重试耗尽通知中的 `appId` 和 `slideId`。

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
| `SLIDE_SYNC_RECOVERY_INVALID_ARGUMENT` | `appId` 或 `slideId` 为空。使用同一次失败通知中的两个非空 ID。 |
| `SLIDE_SYNC_RECOVERY_NOT_READY` | 房间、窗口或 Slide 尚未完成初始化。等待就绪后由业务再次请求；SDK 不自动补发。 |
| `SLIDE_SYNC_RECOVERY_UNAVAILABLE` | 当前没有可用的待补记录，例如记录已过期或操作缓存达到上限。停止对这次记录反复重试，等待有效同步状态或新的失败通知。 |
| `SLIDE_SYNC_RECOVERY_INSTANCE_INVALIDATED` | 原窗口、Slide 或初始化已失效，结束该实例的恢复提示。 |
| `SLIDE_SYNC_RECOVERY_CANCELLED` | 本次恢复已取消，可能因目标更新、连接状态变化或实例销毁。按当前房间状态处理；该码不代表恢复成功。 |
| `RESOURCE_ERROR` | 恢复过程中的资源再次失败，业务可继续提供手动恢复。 |

待补记录从失败时起保留 120 秒，最多缓存 256 条页内操作；记录过期或再接收操作时已达到上限会清掉记录。因此，即使房间保持连接、两个 ID 仍有效，长时间后点击恢复也可能返回 `UNAVAILABLE`。若目标页已经渲染成功，调用仍可能直接成功，不会仅因超过 120 秒而失败。

Native 参数或生命周期错误也可能返回 `NSError`；字符串错误码可用时从 `WhiteSlideSyncRecoveryErrorCodeKey` 读取。

## 验证记录

2026-12-11 在本地 iPhone 16 Pro 上通过两个原生用例：延迟恢复第 4 页；补渲请求挂起时老师翻至第 5/6 页，旧恢复返回 `CANCELLED`，学生最终显示第 6 页。真实截图已核对，设备内 13 个 Bridge 文件通过 Native bundle SHA-256 探针对齐。

测试采用 PR 的生产 Objective-C 源码，QA 包只适配 Demo 控制入口、资源哈希与签名。签名 build 4、四个 Foundation 检查及完整覆盖边界见 [验收记录](validation/slide-sync-recovery-3b2290d.json)。

2026-12-14 补充恢复请求的异常收尾：宿主失效时结束待完成请求，迟到回包不重复通知。本轮 6 项 Foundation 恢复回归、32 项既有 Slide 错误场景及 iOS SDK 模拟器构建通过，未重跑真机；上述真机结果对应 2026-12-11 的源码。

同日进一步调整失效通知时机：先完成旧宿主清理，再从主队列通知业务，允许业务在恢复 completion 中立即重新准备 SDK。更新后的 7 项 Foundation 恢复回归及 SDK 模拟器构建通过，新增用例使用生产 preparation 方法，验证新握手 epoch 和准备请求不会被旧清理覆盖；未重跑真机。详见[本轮验证记录](validation/slide-sync-recovery-lifecycle-20261214.json)。

普通退房也会结束该 Room 的待完成恢复，返回 `SLIDE_SYNC_RECOVERY_CANCELLED`，不等待旧 JS 回包。WebView 保留并重新入房时，迟到响应不会完成旧请求或干扰新请求。最终 Foundation 回归共 9 项通过，覆盖正常退房、退房超时后替换 Room 和旧响应去重。
