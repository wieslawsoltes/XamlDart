library xaml_editor;

export 'src/document/document_edit.dart' show DocumentTextEdit;
export 'src/document/document_tree.dart'
    show DocumentAst, DocumentNodeKind, DocumentNodeSummary, DocumentRange;
export 'src/document/document_snapshot.dart'
    show DocumentSnapshot, NodeInspection;
export 'src/document/document_diff.dart'
    show
        DocumentDiff,
        DocumentDiffOperation,
        NodeAddedDiff,
        NodeRemovedDiff,
        NodeUpdatedDiff,
        ValueChange,
        diffDocumentSnapshots;
export 'src/document/document_patch.dart' show DocumentPatch;
export 'src/document/xaml_serializer.dart' show XamlSerializer;
export 'src/services/schema_service.dart'
    show SchemaService, SchemaState, schemaServiceProvider, widgetRegistryProvider;
export 'src/services/design_metadata_service.dart'
    show
        DesignMetadataService,
        DesignNodeMetadata,
        DesignPropertyDescriptor,
        designMetadataServiceProvider,
        selectedNodeMetadataProvider;
export 'src/commands/document_commands.dart'
    show
        DocumentCommandContext,
        EditorCommand,
        InsertElementCommand,
        DeleteNodeCommand,
        UpdatePropertyCommand,
        TransformElementCommand,
        PropertyAssignment;
export 'src/commands/element_blueprint.dart' show ElementBlueprint;
export 'src/services/document_service.dart';
export 'src/services/command_service.dart';
export 'src/services/selection_service.dart';
export 'src/services/validation_service.dart';
