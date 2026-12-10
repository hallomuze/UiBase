//
//  EvUncheckedSendableBox.swift
//  UiBase
//
//  스레드(작업) 사이로 넘길 수 있다고 **직접 보장하는** 값 상자.
//  UIImage, CGImage 처럼 만든 뒤 바뀌지 않는 값을 백그라운드 작업과 주고받을 때 쓴다.
//  ⚠️ 상자 안 값을 여러 곳에서 동시에 고치면 안전하지 않다. 바뀌지 않는 값에만 쓴다.
//

public struct EvUncheckedSendableBox<Value>: @unchecked Sendable {
    public let value: Value
    public init(_ value: Value) { self.value = value }
}
