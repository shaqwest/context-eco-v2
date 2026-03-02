// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'folder_detail_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$folderDetailControllerHash() =>
    r'df3b5e36047ebaa7b36c84ef41d70c0ed5d642c6';

/// Copied from Dart SDK
class _SystemHash {
  _SystemHash._();

  static int combine(int hash, int value) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + value);
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  static int finish(int hash) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    // ignore: parameter_assignments
    hash = hash ^ (hash >> 11);
    return 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
  }
}

abstract class _$FolderDetailController
    extends BuildlessAutoDisposeAsyncNotifier<FolderDetailData> {
  late final String folderId;

  FutureOr<FolderDetailData> build(
    String folderId,
  );
}

/// See also [FolderDetailController].
@ProviderFor(FolderDetailController)
const folderDetailControllerProvider = FolderDetailControllerFamily();

/// See also [FolderDetailController].
class FolderDetailControllerFamily
    extends Family<AsyncValue<FolderDetailData>> {
  /// See also [FolderDetailController].
  const FolderDetailControllerFamily();

  /// See also [FolderDetailController].
  FolderDetailControllerProvider call(
    String folderId,
  ) {
    return FolderDetailControllerProvider(
      folderId,
    );
  }

  @override
  FolderDetailControllerProvider getProviderOverride(
    covariant FolderDetailControllerProvider provider,
  ) {
    return call(
      provider.folderId,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'folderDetailControllerProvider';
}

/// See also [FolderDetailController].
class FolderDetailControllerProvider
    extends AutoDisposeAsyncNotifierProviderImpl<FolderDetailController,
        FolderDetailData> {
  /// See also [FolderDetailController].
  FolderDetailControllerProvider(
    String folderId,
  ) : this._internal(
          () => FolderDetailController()..folderId = folderId,
          from: folderDetailControllerProvider,
          name: r'folderDetailControllerProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$folderDetailControllerHash,
          dependencies: FolderDetailControllerFamily._dependencies,
          allTransitiveDependencies:
              FolderDetailControllerFamily._allTransitiveDependencies,
          folderId: folderId,
        );

  FolderDetailControllerProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.folderId,
  }) : super.internal();

  final String folderId;

  @override
  FutureOr<FolderDetailData> runNotifierBuild(
    covariant FolderDetailController notifier,
  ) {
    return notifier.build(
      folderId,
    );
  }

  @override
  Override overrideWith(FolderDetailController Function() create) {
    return ProviderOverride(
      origin: this,
      override: FolderDetailControllerProvider._internal(
        () => create()..folderId = folderId,
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        folderId: folderId,
      ),
    );
  }

  @override
  AutoDisposeAsyncNotifierProviderElement<FolderDetailController,
      FolderDetailData> createElement() {
    return _FolderDetailControllerProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is FolderDetailControllerProvider &&
        other.folderId == folderId;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, folderId.hashCode);

    return _SystemHash.finish(hash);
  }
}

mixin FolderDetailControllerRef
    on AutoDisposeAsyncNotifierProviderRef<FolderDetailData> {
  /// The parameter `folderId` of this provider.
  String get folderId;
}

class _FolderDetailControllerProviderElement
    extends AutoDisposeAsyncNotifierProviderElement<FolderDetailController,
        FolderDetailData> with FolderDetailControllerRef {
  _FolderDetailControllerProviderElement(super.provider);

  @override
  String get folderId => (origin as FolderDetailControllerProvider).folderId;
}
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
