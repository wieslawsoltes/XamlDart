export const FX_NAMESPACE_URI = 'urn:fx';

export interface DirectiveAttributeMetadata {
  name: string;
  type?: string;
  description?: string;
  required?: boolean;
}

export interface DirectiveMetadata {
  name: string;
  namespaceUri: string;
  summary: string;
  attributes?: DirectiveAttributeMetadata[];
  allowsChildren?: boolean;
}

export interface DirectiveAttributeDefinition extends DirectiveAttributeMetadata {
  namespaceUri: string;
}

export const FX_DIRECTIVES: DirectiveMetadata[] = [
  {
    name: 'If',
    namespaceUri: FX_NAMESPACE_URI,
    summary: 'Conditionally renders its child content when the test binding evaluates to true.',
    attributes: [
      {
        name: 'test',
        type: 'bool',
        required: true,
        description: 'Binding or expression returning a bool.',
      },
    ],
    allowsChildren: true,
  },
  {
    name: 'Else',
    namespaceUri: FX_NAMESPACE_URI,
    summary: 'Fallback branch for the preceding x:If directive.',
    allowsChildren: true,
  },
  {
    name: 'For',
    namespaceUri: FX_NAMESPACE_URI,
    summary: 'Repeats the child template for each item in the supplied iterable.',
    attributes: [
      {
        name: 'items',
        type: 'Iterable',
        required: true,
        description: 'Binding that resolves to an Iterable.',
      },
      {
        name: 'as',
        type: 'String',
        description: 'Alias used inside the generated item template (defaults to "item").',
      },
      {
        name: 'index',
        type: 'String',
        description: 'Alias for the zero-based index (defaults to "index").',
      },
    ],
    allowsChildren: true,
  },
  {
    name: 'Resources',
    namespaceUri: FX_NAMESPACE_URI,
    summary: 'Declares scoped resources available to child bindings.',
    allowsChildren: true,
  },
  {
    name: 'Resource',
    namespaceUri: FX_NAMESPACE_URI,
    summary: 'Defines a keyed resource entry.',
    attributes: [
      { name: 'key', type: 'String', required: true, description: 'Resource key.' },
      { name: 'value', description: 'Literal, markup extension, or nested element value.' },
      { name: 'dynamic', type: 'bool', description: 'Use dynamic resource semantics when true.' },
    ],
    allowsChildren: true,
  },
  {
    name: 'VisualStates',
    namespaceUri: FX_NAMESPACE_URI,
    summary: 'Declares named visual states for the owning element.',
    attributes: [
      { name: 'initial', type: 'String', description: 'Name of the default state.' },
    ],
    allowsChildren: true,
  },
  {
    name: 'VisualState',
    namespaceUri: FX_NAMESPACE_URI,
    summary: 'Describes property setters for a given visual state.',
    attributes: [
      { name: 'name', type: 'String', required: true },
    ],
    allowsChildren: true,
  },
  {
    name: 'Setter',
    namespaceUri: FX_NAMESPACE_URI,
    summary: 'Assigns a property/value pair within a visual state.',
    attributes: [
      { name: 'property', type: 'String', required: true },
      { name: 'value', description: 'Literal, binding, or markup extension.', required: true },
    ],
  },
  {
    name: 'Triggers',
    namespaceUri: FX_NAMESPACE_URI,
    summary: 'Groups state triggers associated with the owning element.',
    allowsChildren: true,
  },
  {
    name: 'Trigger',
    namespaceUri: FX_NAMESPACE_URI,
    summary: 'Describes a VisualState trigger (usually via the {Trigger ...} markup extension).',
    attributes: [
      { name: 'state', type: 'String', required: true },
      {
        name: 'condition',
        description: 'Trigger descriptor, typically expressed via {Trigger ...}.',
        required: true,
      },
      {
        name: 'binding',
        description: 'Optional binding used when defining simple bool triggers.',
      },
    ],
  },
  {
    name: 'ItemTemplate',
    namespaceUri: FX_NAMESPACE_URI,
    summary: 'Wraps list item templates compiled into builder closures.',
    allowsChildren: true,
  },
  {
    name: 'Routes',
    namespaceUri: FX_NAMESPACE_URI,
    summary: 'Groups named routes for declarative navigation.',
    allowsChildren: true,
  },
  {
    name: 'Route',
    namespaceUri: FX_NAMESPACE_URI,
    summary: 'Declares a single route entry.',
    attributes: [
      { name: 'path', type: 'String', required: true },
      { name: 'page', type: 'String', description: 'Generated widget or handler for the route.' },
      { name: 'builder', type: 'String', description: 'Optional builder identifier.' },
    ],
  },
];

export const FX_ATTRIBUTES: DirectiveAttributeDefinition[] = [
  {
    namespaceUri: FX_NAMESPACE_URI,
    name: 'Class',
    description: 'Specifies the generated widget class name (e.g., pages/CounterPage).',
  },
  {
    namespaceUri: FX_NAMESPACE_URI,
    name: 'DataType',
    description: 'Fully qualified ViewModel type (package:uri#Type).',
  },
  {
    namespaceUri: FX_NAMESPACE_URI,
    name: 'Name',
    description: 'Assigns an x:Name for bindings and runtime lookup.',
  },
  {
    namespaceUri: FX_NAMESPACE_URI,
    name: 'Key',
    description: 'Resource dictionary key.',
  },
  {
    namespaceUri: FX_NAMESPACE_URI,
    name: 'AdapterSignature',
    description: 'Auto-generated hash capturing the ViewModel adapter contract.',
  },
];
