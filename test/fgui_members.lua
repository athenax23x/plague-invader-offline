-- What the C# side of the user interface offers to scripts: class = { base, methods, readable, writable }.
-- Reading any other name on such an object is an error on the phone.
return {
EventDispatcher = { false,
    "AddEventListener RemoveEventListener AddCapture RemoveCapture RemoveEventListeners hasEventListeners " ..
    "isDispatching DispatchEvent BubbleEvent BroadcastEvent",
    "",
    "",
},
Controller = { "EventDispatcher",
    "Dispose SetSelectedIndex SetSelectedPage GetPageName GetPageId GetPageIdByName AddPage AddPageAt RemovePage " ..
    "RemovePageAt ClearPages HasPage RunActions Setup",
    "name onChanged selectedIndex selectedPage previsousIndex previousPage pageCount",
    "name selectedIndex selectedPage",
},
EventListener = { false,
    "AddCapture RemoveCapture Add Remove Set Clear Call BubbleCall BroadcastCall",
    "type isEmpty isDispatching",
    "",
},
Transition = { false,
    "Play PlayReverse ChangePlayTimes SetAutoPlay Stop SetPaused Dispose SetValue SetHook ClearHooks SetTarget " ..
    "SetDuration GetLabelTime OnTweenStart OnTweenUpdate OnTweenComplete OnTweenKiled Setup",
    "invalidateBatchingEveryFrame name playing totalDuration timeScale ignoreEngineTimeScale",
    "invalidateBatchingEveryFrame timeScale ignoreEngineTimeScale",
},
GObject = { "EventDispatcher",
    "SetXY SetPosition Center MakeFullScreen SetSize SetScale SetPivot RequestFocus SetHome GetGear " ..
    "InvalidateBatchingState HandleControllerChanged AddRelation RemoveRelation RemoveFromParent StartDrag StopDrag " ..
    "LocalToGlobal GlobalToLocal LocalToRoot RootToLocal WorldToLocal TransformPoint TransformRect Dispose " ..
    "ConstructFromResource Setup_BeforeAdd Setup_AfterAdd TweenMove TweenMoveX TweenMoveY TweenScale TweenScaleX " ..
    "TweenScaleY TweenResize TweenFade TweenRotate",
    "name data sourceWidth sourceHeight initWidth initHeight minWidth maxWidth minHeight maxHeight dragBounds " ..
    "packageItem id relations parent displayObject draggingObject iTag iTagExt iTagSystem sTag onClick onRightClick " ..
    "onTouchBegin onTouchMove onTouchEnd onRollOver onRollOut onAddedToStage onRemovedFromStage onKeyDown onClickLink " ..
    "onPositionChanged onSizeChanged onDragStart onDragMove onDragEnd onGearStop onFocusIn onFocusOut x y z xy " ..
    "position width height size actualWidth actualHeight xMin yMin scaleX scaleY scale skew pivotX pivotY pivot " ..
    "pivotAsAnchor touchable grayed enabled rotation rotationX rotationY alpha visible sortingOrder focusable tabStop " ..
    "focused tooltips cursor filter blendMode gameObjectName inContainer onStage resourceURL gearXY gearSize gearLook " ..
    "group root text icon draggable dragging isDisposed asImage asCom asButton asLabel asProgress asSlider asComboBox " ..
    "asTextField asRichTextField asTextInput asLoader asLoader3D asList asGraph asGroup asMovieClip asTree treeNode",
    "name data sourceWidth sourceHeight initWidth initHeight minWidth maxWidth minHeight maxHeight dragBounds " ..
    "packageItem iTag iTagExt iTagSystem sTag x y z xy position width height size xMin yMin scaleX scaleY scale skew " ..
    "pivotX pivotY pivot pivotAsAnchor touchable grayed enabled rotation rotationX rotationY alpha visible " ..
    "sortingOrder focusable tabStop tooltips cursor filter blendMode gameObjectName group text icon draggable",
},
GComponent = { "GObject",
    "Dispose InvalidateBatchingState AddChild AddChildAt RemoveChild RemoveChildAt RemoveChildren GetChildAt GetChild " ..
    "GetChildByPath GetVisibleChild GetChildInGroup GetChildren GetChildIndex SetChildIndex SetChildIndexBefore " ..
    "SwapChildren SwapChildrenAt IsAncestorOf ChangeChildrenOrder AddController GetControllerAt GetController " ..
    "RemoveController GetTransitionAt GetTransition IsChildInView GetFirstChildInView HandleControllerChanged " ..
    "SetBoundsChangedFlag EnsureBoundsCorrect GetSnappingPosition GetSnappingPositionWithDir ConstructFromResource " ..
    "ConstructFromXML Setup_AfterAdd",
    "rootContainer container scrollPane onDrop fairyBatching opaque margin childrenRenderOrder apexIndex " ..
    "tabStopChildren numChildren numControllers numTransitions Controllers Transitions clipSoftness mask reversedMask " ..
    "baseUserData viewWidth viewHeight",
    "fairyBatching opaque margin childrenRenderOrder apexIndex tabStopChildren clipSoftness mask reversedMask " ..
    "viewWidth viewHeight",
},
Window = { "GComponent",
    "AddUISource Show ShowOn Hide HideImmediately CenterOn ToggleStatus BringToFront ShowModalWait CloseModalWait " ..
    "Init Dispose Close",
    "bringToFontOnClick contentPane frame closeButton dragArea contentArea modalWaitingPane isShowing isTop modal " ..
    "modalWaiting",
    "bringToFontOnClick contentPane closeButton dragArea contentArea modal",
},
LuaWindow = { "Window",
    "ConnectLua Dispose",
    "",
    "",
},
GTextField = { "GObject",
    "SetVar FlushVars HasCharacter SetOutlineColor SetShadowColor Setup_BeforeAdd Setup_AfterAdd",
    "text templateVars textFormat color align verticalAlign singleLine stroke strokeColor shadowColor shadowOffset " ..
    "UBBEnabled autoSize textWidth textHeight",
    "text templateVars textFormat color align verticalAlign singleLine stroke strokeColor shadowColor shadowOffset " ..
    "UBBEnabled autoSize",
},
GRichTextField = { "GTextField",
    "",
    "richTextField emojies",
    "emojies",
},
GTextInput = { "GTextField",
    "SetSelection ReplaceSelection Setup_BeforeAdd",
    "inputTextField onChanged onSubmit editable hideInput maxLength restrict displayAsPassword caretPosition " ..
    "promptText keyboardInput keyboardType disableIME emojies border corner borderColor backgroundColor " ..
    "mouseWheelEnabled",
    "editable hideInput maxLength restrict displayAsPassword caretPosition promptText keyboardInput keyboardType " ..
    "disableIME emojies border corner borderColor backgroundColor mouseWheelEnabled",
},
GList = { "GComponent",
    "Dispose GetFromPool AddItemFromPool AddChildAt RemoveChildAt RemoveChildToPoolAt RemoveChildToPool " ..
    "RemoveChildrenToPool GetSelection AddSelection RemoveSelection ClearSelection SelectAll SelectNone SelectReverse " ..
    "EnableSelectionFocusEvents EnableArrowKeyNavigation HandleArrowKey ResizeToFit HandleControllerChanged " ..
    "ScrollToView GetFirstChildInView ChildIndexToItemIndex ItemIndexToChildIndex SetVirtual SetVirtualAndLoop " ..
    "RefreshVirtualList GetSnappingPositionWithDir Setup_BeforeAdd Setup_AfterAdd",
    "foldInvisibleItems selectionMode itemRenderer itemProvider scrollItemToViewOnClick onClickItem onRightClickItem " ..
    "defaultItem layout lineCount columnCount lineGap columnGap align verticalAlign autoResizeItem defaultItemSize " ..
    "itemPool selectedIndex selectionController touchItem isVirtual numItems",
    "foldInvisibleItems selectionMode itemRenderer itemProvider scrollItemToViewOnClick defaultItem layout lineCount " ..
    "columnCount lineGap columnGap align verticalAlign autoResizeItem defaultItemSize selectedIndex " ..
    "selectionController numItems",
},
GLoader = { "GObject",
    "Dispose Advance Setup_BeforeAdd",
    "showErrorSign url icon align verticalAlign fill shrinkOnly autoSize playing frame timeScale " ..
    "ignoreEngineTimeScale material shader color fillMethod fillOrigin fillClockwise fillAmount image movieClip " ..
    "component texture filter blendMode",
    "showErrorSign url icon align verticalAlign fill shrinkOnly autoSize playing frame timeScale " ..
    "ignoreEngineTimeScale material shader color fillMethod fillOrigin fillClockwise fillAmount texture filter " ..
    "blendMode",
},
GImage = { "GObject",
    "ConstructFromResource Setup_BeforeAdd",
    "color flip fillMethod fillOrigin fillClockwise fillAmount texture material shader",
    "color flip fillMethod fillOrigin fillClockwise fillAmount texture material shader",
},
GGraph = { "GObject",
    "ReplaceMe AddBeforeMe AddAfterMe SetNativeObject DrawRect DrawRoundRect DrawEllipse DrawPolygon Setup_BeforeAdd",
    "color shape",
    "color",
},
GGroup = { "GObject",
    "SetBoundsChangedFlag EnsureBoundsCorrect Setup_BeforeAdd Setup_AfterAdd",
    "layout lineGap columnGap excludeInvisibles autoSizeDisabled mainGridMinSize mainGridIndex",
    "layout lineGap columnGap excludeInvisibles autoSizeDisabled mainGridMinSize mainGridIndex",
},
GMovieClip = { "GObject",
    "Rewind SyncStatus Advance SetPlaySettings ConstructFromResource Setup_BeforeAdd",
    "onPlayEnd playing frame color flip material shader timeScale ignoreEngineTimeScale",
    "playing frame color flip material shader timeScale ignoreEngineTimeScale",
},
GRoot = { "GComponent",
    "Dispose SetContentScaleFactor ApplyContentScaleFactor ShowWindow HideWindow HideWindowImmediately BringToFront " ..
    "ShowModalWait CloseModalWait CloseAllExceptModals CloseAllWindows GetTopWindow DisplayObjectToGObject ShowPopup " ..
    "GetPoupPosition TogglePopup HidePopup ShowTooltips ShowTooltipsWin HideTooltips EnableSound DisableSound " ..
    "PlayOneShotSound",
    "contentScaleFactor contentScaleLevel inst modalLayer hasModalWindow modalWaiting touchTarget hasAnyPopup focus " ..
    "soundVolume",
    "focus soundVolume",
},
GButton = { "GComponent",
    "FireClick GetTextField HandleControllerChanged Setup_AfterAdd",
    "sound SoundName soundVolumeScale changeStateOnClick linkedPopup UP DOWN OVER SELECTED_OVER DISABLED " ..
    "SELECTED_DISABLED onChanged icon title text selectedIcon selectedTitle titleColor color titleFontSize selected " ..
    "mode relatedController relatedPageId",
    "sound SoundName soundVolumeScale changeStateOnClick linkedPopup icon title text selectedIcon selectedTitle " ..
    "titleColor color titleFontSize selected mode relatedController relatedPageId",
},
GLabel = { "GComponent",
    "GetTextField Setup_AfterAdd",
    "icon title text editable titleColor titleFontSize color",
    "icon title text editable titleColor titleFontSize color",
},
GComboBox = { "GComponent",
    "ApplyListChange GetTextField HandleControllerChanged Dispose Setup_AfterAdd UpdateDropdownList",
    "visibleItemCount dropdown sound soundVolumeScale onChanged icon title text titleColor titleFontSize items icons " ..
    "values itemList valueList iconList selectedIndex selectionController value popupDirection",
    "visibleItemCount dropdown sound soundVolumeScale icon title text titleColor titleFontSize items icons values " ..
    "selectedIndex selectionController value popupDirection",
},
GProgressBar = { "GComponent",
    "TweenValue Update Setup_AfterAdd",
    "titleType min max value reverse",
    "titleType min max value reverse",
},
GSlider = { "GComponent",
    "Setup_AfterAdd",
    "changeOnClick canDrag onChanged onGripTouchEnd titleType min max value wholeNumbers",
    "changeOnClick canDrag titleType min max value wholeNumbers",
},
GScrollBar = { "GComponent",
    "SetScrollPane SetDisplayPerc setScrollPerc",
    "minSize gripDragging",
    "",
},
GLuaComponent = { "GComponent",
    "Dispose",
    "",
    "",
},
GLuaButton = { "GButton",
    "Dispose",
    "",
    "",
},
GLuaLabel = { "GLabel",
    "Dispose",
    "",
    "",
},
GLuaComboBox = { "GComboBox",
    "Dispose",
    "",
    "",
},
GLuaProgressBar = { "GProgressBar",
    "Dispose",
    "",
    "",
},
GLuaSlider = { "GSlider",
    "Dispose",
    "",
    "",
},
ExLoader = { "GLoader",
    "StopDownImage Dispose GetNativeFile GetFullPath GetNetResBundleName ExchangeNetResPath GetNetResTexture " ..
    "GetNetToLocal",
    "URL_PREFIX I18N_PREFIX URL_HTTPS URL_HTTP File_PREFIX URL_ROOT isAsyn mLastPath _Texture StarDownFunc DownFunc " ..
    "EndDownFunc ErrorDownFunc isMustDownLoad nMaxDownCount",
    "URL_ROOT isAsyn mLastPath _Texture StarDownFunc DownFunc EndDownFunc ErrorDownFunc isMustDownLoad nMaxDownCount",
},
}
