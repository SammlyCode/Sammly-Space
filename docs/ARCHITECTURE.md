# Architecture — Sammly Space

```text
Sources/SammlySpace/
├── Core/
│   ├── Models.swift       # Pure types, APFS accounting, exact byte math, preferences
│   ├── Engines.swift      # VolumeAccountingEngine, NativeScannerEngine, DuplicateAndLargeFileEngine, DiffEngine, ForecastEngine, CleanupPlannerEngine
│   ├── Detectors.swift    # 13 AI tool detectors, local Git ProjectInspector, 10 service detectors, DevToolsDetector
│   ├── DemoData.swift     # 100% synthetic demo dataset (isolated from real snapshots)
│   └── AppStore.swift     # Application Support persistence, V2 migration, PrivacyRedactor, exports
├── UI/
│   ├── DesignSystem.swift # Brand logo mark, cards, SegmentedStorageBar, TreemapView, SunburstView, CapacityRing
│   ├── OnboardingView.swift
│   ├── PrimaryViews.swift # Overview, SpaceGrowth, StorageExplorer, LargeFilesDuplicates
│   ├── SecondaryViews.swift # AITools, Projects, Development, Services, CleanupPlanner, History, Settings
│   └── MenuBarV3View.swift
└── App/
    └── SammlySpaceApp.swift # @main, single-instance guard, MenuBarExtra, headless Demo QA renderer
```

## Key Design Decisions
- **Pure Swift + Foundation:** No runtime dependency on Python, Node, or Electron.
- **Structured APFS plist:** Parses `diskutil apfs list -plist` via `PropertyListSerialization` so container ceiling equals `data + sibling system volumes + overhead + free`.
- **Hardlink & iCloud Safety:** Deduplicates hardlinks by `fileResourceIdentifier` and skips `.notDownloaded` ubiquitous items to avoid triggering downloads.
- **Read-Only First:** All scanners and planners are strictly non-destructive.
