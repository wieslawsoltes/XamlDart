// GENERATED CODE - DO NOT MODIFY
// Source: tool/generate_runtime_widget_builders.dart
// ignore_for_file: non_constant_identifier_names, no_leading_underscores_for_local_identifiers, unnecessary_import, prefer_is_empty

import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:xaml_runtime/runtime.dart';
import 'package:xaml_runtime_loader/runtime_widget_factory.dart';

final Map<String, RuntimeWidgetBuilder> generatedRuntimeWidgetBuilders = {
  'urn:flutter::AlertDialog': _buildurn_flutter_AlertDialog_748218159,
  'urn:flutter::Align': _buildurn_flutter_Align_748218159,
  'urn:flutter::AppBar': _buildurn_flutter_AppBar_748218159,
  'urn:flutter::AspectRatio': _buildurn_flutter_AspectRatio_748218159,
  'urn:flutter::Card': _buildurn_flutter_Card_748218159,
  'urn:flutter::Center': _buildurn_flutter_Center_748218159,
  'urn:flutter::Checkbox': _buildurn_flutter_Checkbox_748218159,
  'urn:flutter::CircularProgressIndicator': _buildurn_flutter_CircularProgressIndicator_748218159,
  'urn:flutter::ClipRRect': _buildurn_flutter_ClipRRect_748218159,
  'urn:flutter::Column': _buildurn_flutter_Column_748218159,
  'urn:flutter::ConstrainedBox': _buildurn_flutter_ConstrainedBox_748218159,
  'urn:flutter::Container': _buildurn_flutter_Container_748218159,
  'urn:flutter::DecoratedBox': _buildurn_flutter_DecoratedBox_748218159,
  'urn:flutter::Divider': _buildurn_flutter_Divider_748218159,
  'urn:flutter::DropdownButton': _buildurn_flutter_DropdownButton_748218159,
  'urn:flutter::ElevatedButton': _buildurn_flutter_ElevatedButton_748218159,
  'urn:flutter::Expanded': _buildurn_flutter_Expanded_748218159,
  'urn:flutter::Flexible': _buildurn_flutter_Flexible_748218159,
  'urn:flutter::FloatingActionButton': _buildurn_flutter_FloatingActionButton_748218159,
  'urn:flutter::Form': _buildurn_flutter_Form_748218159,
  'urn:flutter::GestureDetector': _buildurn_flutter_GestureDetector_748218159,
  'urn:flutter::GridView': _buildurn_flutter_GridView_748218159,
  'urn:flutter::Hero': _buildurn_flutter_Hero_748218159,
  'urn:flutter::Icon': _buildurn_flutter_Icon_748218159,
  'urn:flutter::IconButton': _buildurn_flutter_IconButton_748218159,
  'urn:flutter::InkWell': _buildurn_flutter_InkWell_748218159,
  'urn:flutter::LinearProgressIndicator': _buildurn_flutter_LinearProgressIndicator_748218159,
  'urn:flutter::ListTile': _buildurn_flutter_ListTile_748218159,
  'urn:flutter::ListView': _buildurn_flutter_ListView_748218159,
  'urn:flutter::MaterialApp': _buildurn_flutter_MaterialApp_748218159,
  'urn:flutter::Opacity': _buildurn_flutter_Opacity_748218159,
  'urn:flutter::OutlinedButton': _buildurn_flutter_OutlinedButton_748218159,
  'urn:flutter::Padding': _buildurn_flutter_Padding_748218159,
  'urn:flutter::Page': _buildurn_flutter_Page_748218159,
  'urn:flutter::PageView': _buildurn_flutter_PageView_748218159,
  'urn:flutter::Positioned': _buildurn_flutter_Positioned_748218159,
  'urn:flutter::Row': _buildurn_flutter_Row_748218159,
  'urn:flutter::SafeArea': _buildurn_flutter_SafeArea_748218159,
  'urn:flutter::Scaffold': _buildurn_flutter_Scaffold_748218159,
  'urn:flutter::SingleChildScrollView': _buildurn_flutter_SingleChildScrollView_748218159,
  'urn:flutter::SizedBox': _buildurn_flutter_SizedBox_748218159,
  'urn:flutter::Slider': _buildurn_flutter_Slider_748218159,
  'urn:flutter::Spacer': _buildurn_flutter_Spacer_748218159,
  'urn:flutter::Stack': _buildurn_flutter_Stack_748218159,
  'urn:flutter::Switch': _buildurn_flutter_Switch_748218159,
  'urn:flutter::Text': _buildurn_flutter_Text_748218159,
  'urn:flutter::TextButton': _buildurn_flutter_TextButton_748218159,
  'urn:flutter::TextField': _buildurn_flutter_TextField_748218159,
  'urn:flutter::Visibility': _buildurn_flutter_Visibility_748218159,
  'urn:flutter::Wrap': _buildurn_flutter_Wrap_748218159,
};

Widget _buildurn_flutter_AlertDialog_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _title = context.child('title');
  if (_title != null) {
    namedArgs[#title] = _title;
  }
  final _content = context.child('content');
  if (_content != null) {
    namedArgs[#content] = _content;
  }
  final _actions = context.children('actions');
  namedArgs[#actions] = _actions;
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    AlertDialog.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Align_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _alignment = context.value<AlignmentGeometry>('alignment');
  if (_alignment != null) {
    namedArgs[#alignment] = _alignment;
  }
  final _widthFactor = context.value<double>('widthFactor');
  if (_widthFactor != null) {
    namedArgs[#widthFactor] = _widthFactor;
  }
  final _heightFactor = context.value<double>('heightFactor');
  if (_heightFactor != null) {
    namedArgs[#heightFactor] = _heightFactor;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Align.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_AppBar_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _title = context.child('title');
  if (_title != null) {
    namedArgs[#title] = _title;
  }
  final _leading = context.child('leading');
  if (_leading != null) {
    namedArgs[#leading] = _leading;
  }
  final _actions = context.children('actions');
  namedArgs[#actions] = _actions;
  final _backgroundColor = context.value<Color>('backgroundColor');
  if (_backgroundColor != null) {
    namedArgs[#backgroundColor] = _backgroundColor;
  }
  final _centerTitle = context.value<bool>('centerTitle');
  if (_centerTitle != null) {
    namedArgs[#centerTitle] = _centerTitle;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    AppBar.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_AspectRatio_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  namedArgs[#aspectRatio] = context.requireValue<double>('aspectRatio');
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    AspectRatio.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Card_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _margin = context.value<EdgeInsets>('margin');
  if (_margin != null) {
    namedArgs[#margin] = _margin;
  }
  final _color = context.value<Color>('color');
  if (_color != null) {
    namedArgs[#color] = _color;
  }
  final _elevation = context.value<double>('elevation');
  if (_elevation != null) {
    namedArgs[#elevation] = _elevation;
  }
  final _shape = context.value<ShapeBorder>('shape');
  if (_shape != null) {
    namedArgs[#shape] = _shape;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Card.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Center_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Center.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Checkbox_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  namedArgs[#value] = context.requireValue<bool?>('value');
  final _onChanged = context.value<ValueChanged<bool?>>('onChanged');
  if (_onChanged != null) {
    namedArgs[#onChanged] = _onChanged;
  }
  final _activeColor = context.value<Color>('activeColor');
  if (_activeColor != null) {
    namedArgs[#activeColor] = _activeColor;
  }
  final _tristate = context.value<bool>('tristate');
  if (_tristate != null) {
    namedArgs[#tristate] = _tristate;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Checkbox.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_CircularProgressIndicator_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _value = context.value<double>('value');
  if (_value != null) {
    namedArgs[#value] = _value;
  }
  final _backgroundColor = context.value<Color>('backgroundColor');
  if (_backgroundColor != null) {
    namedArgs[#backgroundColor] = _backgroundColor;
  }
  final _color = context.value<Color>('color');
  if (_color != null) {
    namedArgs[#color] = _color;
  }
  final _strokeWidth = context.value<double>('strokeWidth');
  if (_strokeWidth != null) {
    namedArgs[#strokeWidth] = _strokeWidth;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    CircularProgressIndicator.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_ClipRRect_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _borderRadius = context.value<BorderRadius>('borderRadius');
  if (_borderRadius != null) {
    namedArgs[#borderRadius] = _borderRadius;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    ClipRRect.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Column_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _children = context.children('children');
  namedArgs[#children] = _children;
  final _mainAxisAlignment = context.value<MainAxisAlignment>('mainAxisAlignment');
  if (_mainAxisAlignment != null) {
    namedArgs[#mainAxisAlignment] = _mainAxisAlignment;
  }
  final _crossAxisAlignment = context.value<CrossAxisAlignment>('crossAxisAlignment');
  if (_crossAxisAlignment != null) {
    namedArgs[#crossAxisAlignment] = _crossAxisAlignment;
  }
  final _mainAxisSize = context.value<MainAxisSize>('mainAxisSize');
  if (_mainAxisSize != null) {
    namedArgs[#mainAxisSize] = _mainAxisSize;
  }
  final _textBaseline = context.value<TextBaseline>('textBaseline');
  if (_textBaseline != null) {
    namedArgs[#textBaseline] = _textBaseline;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Column.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_ConstrainedBox_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  namedArgs[#constraints] = context.requireValue<BoxConstraints>('constraints');
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    ConstrainedBox.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Container_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _alignment = context.value<AlignmentGeometry>('alignment');
  if (_alignment != null) {
    namedArgs[#alignment] = _alignment;
  }
  final _padding = context.value<EdgeInsets>('padding');
  if (_padding != null) {
    namedArgs[#padding] = _padding;
  }
  final _margin = context.value<EdgeInsets>('margin');
  if (_margin != null) {
    namedArgs[#margin] = _margin;
  }
  final _color = context.value<Color>('color');
  if (_color != null) {
    namedArgs[#color] = _color;
  }
  final _width = context.value<double>('width');
  if (_width != null) {
    namedArgs[#width] = _width;
  }
  final _height = context.value<double>('height');
  if (_height != null) {
    namedArgs[#height] = _height;
  }
  final _decoration = context.value<Decoration>('decoration');
  if (_decoration != null) {
    namedArgs[#decoration] = _decoration;
  }
  final _constraints = context.value<BoxConstraints>('constraints');
  if (_constraints != null) {
    namedArgs[#constraints] = _constraints;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Container.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_DecoratedBox_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  namedArgs[#decoration] = context.requireValue<Decoration>('decoration');
  final _position = context.value<DecorationPosition>('position');
  if (_position != null) {
    namedArgs[#position] = _position;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    DecoratedBox.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Divider_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _height = context.value<double>('height');
  if (_height != null) {
    namedArgs[#height] = _height;
  }
  final _thickness = context.value<double>('thickness');
  if (_thickness != null) {
    namedArgs[#thickness] = _thickness;
  }
  final _indent = context.value<double>('indent');
  if (_indent != null) {
    namedArgs[#indent] = _indent;
  }
  final _endIndent = context.value<double>('endIndent');
  if (_endIndent != null) {
    namedArgs[#endIndent] = _endIndent;
  }
  final _color = context.value<Color>('color');
  if (_color != null) {
    namedArgs[#color] = _color;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Divider.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_DropdownButton_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _value = context.value<dynamic>('value');
  if (_value != null) {
    namedArgs[#value] = _value;
  }
  final _items = context.children('items').cast<DropdownMenuItem<dynamic>>().toList();
  namedArgs[#items] = _items;
  final _onChanged = context.value<ValueChanged<dynamic>>('onChanged');
  if (_onChanged != null) {
    namedArgs[#onChanged] = _onChanged;
  }
  final _hint = context.child('hint');
  if (_hint != null) {
    namedArgs[#hint] = _hint;
  }
  final _isExpanded = context.value<bool>('isExpanded');
  if (_isExpanded != null) {
    namedArgs[#isExpanded] = _isExpanded;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    DropdownButton.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_ElevatedButton_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _onPressed = context.value<VoidCallback>('onPressed');
  if (_onPressed != null) {
    namedArgs[#onPressed] = _onPressed;
  }
  final _onLongPress = context.value<VoidCallback>('onLongPress');
  if (_onLongPress != null) {
    namedArgs[#onLongPress] = _onLongPress;
  }
  final _style = context.value<ButtonStyle>('style');
  if (_style != null) {
    namedArgs[#style] = _style;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    ElevatedButton.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Expanded_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _flex = context.value<int>('flex');
  if (_flex != null) {
    namedArgs[#flex] = _flex;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Expanded.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Flexible_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _flex = context.value<int>('flex');
  if (_flex != null) {
    namedArgs[#flex] = _flex;
  }
  final _fit = context.value<FlexFit>('fit');
  if (_fit != null) {
    namedArgs[#fit] = _fit;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Flexible.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_FloatingActionButton_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _onPressed = context.value<VoidCallback>('onPressed');
  if (_onPressed != null) {
    namedArgs[#onPressed] = _onPressed;
  }
  final _tooltip = context.value<String>('tooltip');
  if (_tooltip != null) {
    namedArgs[#tooltip] = _tooltip;
  }
  final _heroTag = context.value<Object>('heroTag');
  if (_heroTag != null) {
    namedArgs[#heroTag] = _heroTag;
  }
  final _backgroundColor = context.value<Color>('backgroundColor');
  if (_backgroundColor != null) {
    namedArgs[#backgroundColor] = _backgroundColor;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    FloatingActionButton.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Form_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _key = context.value<GlobalKey<FormState>>('key');
  if (_key != null) {
    namedArgs[#key] = _key;
  }
  final _autovalidateMode = context.value<AutovalidateMode>('autovalidateMode');
  if (_autovalidateMode != null) {
    namedArgs[#autovalidateMode] = _autovalidateMode;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Form.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_GestureDetector_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _onTap = context.value<GestureTapCallback>('onTap');
  if (_onTap != null) {
    namedArgs[#onTap] = _onTap;
  }
  final _onDoubleTap = context.value<GestureTapCallback>('onDoubleTap');
  if (_onDoubleTap != null) {
    namedArgs[#onDoubleTap] = _onDoubleTap;
  }
  final _onLongPress = context.value<GestureLongPressCallback>('onLongPress');
  if (_onLongPress != null) {
    namedArgs[#onLongPress] = _onLongPress;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    GestureDetector.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_GridView_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _children = context.children('children');
  namedArgs[#children] = _children;
  namedArgs[#gridDelegate] = context.requireValue<SliverGridDelegate>('gridDelegate');
  final _padding = context.value<EdgeInsets>('padding');
  if (_padding != null) {
    namedArgs[#padding] = _padding;
  }
  final _scrollDirection = context.value<Axis>('scrollDirection');
  if (_scrollDirection != null) {
    namedArgs[#scrollDirection] = _scrollDirection;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    GridView.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Hero_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  namedArgs[#tag] = context.requireValue<Object>('tag');
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Hero.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Icon_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  while (positionalArgs.length <= 0) {
    positionalArgs.add(null);
  }
  positionalArgs[0] = context.requireValue<IconData>('icon');
  final _size = context.value<double>('size');
  if (_size != null) {
    namedArgs[#size] = _size;
  }
  final _color = context.value<Color>('color');
  if (_color != null) {
    namedArgs[#color] = _color;
  }
  final _semanticLabel = context.value<String>('semanticLabel');
  if (_semanticLabel != null) {
    namedArgs[#semanticLabel] = _semanticLabel;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Icon.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_IconButton_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  namedArgs[#icon] = context.requireChild('icon');
  final _onPressed = context.value<VoidCallback>('onPressed');
  if (_onPressed != null) {
    namedArgs[#onPressed] = _onPressed;
  }
  final _tooltip = context.value<String>('tooltip');
  if (_tooltip != null) {
    namedArgs[#tooltip] = _tooltip;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    IconButton.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_InkWell_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _onTap = context.value<GestureTapCallback>('onTap');
  if (_onTap != null) {
    namedArgs[#onTap] = _onTap;
  }
  final _onLongPress = context.value<GestureLongPressCallback>('onLongPress');
  if (_onLongPress != null) {
    namedArgs[#onLongPress] = _onLongPress;
  }
  final _borderRadius = context.value<BorderRadius>('borderRadius');
  if (_borderRadius != null) {
    namedArgs[#borderRadius] = _borderRadius;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    InkWell.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_LinearProgressIndicator_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _value = context.value<double>('value');
  if (_value != null) {
    namedArgs[#value] = _value;
  }
  final _backgroundColor = context.value<Color>('backgroundColor');
  if (_backgroundColor != null) {
    namedArgs[#backgroundColor] = _backgroundColor;
  }
  final _color = context.value<Color>('color');
  if (_color != null) {
    namedArgs[#color] = _color;
  }
  final _minHeight = context.value<double>('minHeight');
  if (_minHeight != null) {
    namedArgs[#minHeight] = _minHeight;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    LinearProgressIndicator.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_ListTile_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _title = context.child('title');
  if (_title != null) {
    namedArgs[#title] = _title;
  }
  final _subtitle = context.child('subtitle');
  if (_subtitle != null) {
    namedArgs[#subtitle] = _subtitle;
  }
  final _leading = context.child('leading');
  if (_leading != null) {
    namedArgs[#leading] = _leading;
  }
  final _trailing = context.child('trailing');
  if (_trailing != null) {
    namedArgs[#trailing] = _trailing;
  }
  final _onTap = context.value<VoidCallback>('onTap');
  if (_onTap != null) {
    namedArgs[#onTap] = _onTap;
  }
  final _isThreeLine = context.value<bool>('isThreeLine');
  if (_isThreeLine != null) {
    namedArgs[#isThreeLine] = _isThreeLine;
  }
  final _dense = context.value<bool>('dense');
  if (_dense != null) {
    namedArgs[#dense] = _dense;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    ListTile.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_ListView_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _children = context.children('children');
  namedArgs[#children] = _children;
  final _padding = context.value<EdgeInsets>('padding');
  if (_padding != null) {
    namedArgs[#padding] = _padding;
  }
  final _scrollDirection = context.value<Axis>('scrollDirection');
  if (_scrollDirection != null) {
    namedArgs[#scrollDirection] = _scrollDirection;
  }
  final _shrinkWrap = context.value<bool>('shrinkWrap');
  if (_shrinkWrap != null) {
    namedArgs[#shrinkWrap] = _shrinkWrap;
  }
  final _reverse = context.value<bool>('reverse');
  if (_reverse != null) {
    namedArgs[#reverse] = _reverse;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    ListView.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_MaterialApp_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _home = context.child('home');
  if (_home != null) {
    namedArgs[#home] = _home;
  }
  final _title = context.value<String>('title');
  if (_title != null) {
    namedArgs[#title] = _title;
  }
  final _theme = context.value<ThemeData>('theme');
  if (_theme != null) {
    namedArgs[#theme] = _theme;
  }
  final _debugShowCheckedModeBanner = context.value<bool>('debugShowCheckedModeBanner');
  if (_debugShowCheckedModeBanner != null) {
    namedArgs[#debugShowCheckedModeBanner] = _debugShowCheckedModeBanner;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    MaterialApp.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Opacity_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  namedArgs[#opacity] = context.requireValue<double>('opacity');
  final _alwaysIncludeSemantics = context.value<bool>('alwaysIncludeSemantics');
  if (_alwaysIncludeSemantics != null) {
    namedArgs[#alwaysIncludeSemantics] = _alwaysIncludeSemantics;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Opacity.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_OutlinedButton_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _onPressed = context.value<VoidCallback>('onPressed');
  if (_onPressed != null) {
    namedArgs[#onPressed] = _onPressed;
  }
  final _onLongPress = context.value<VoidCallback>('onLongPress');
  if (_onLongPress != null) {
    namedArgs[#onLongPress] = _onLongPress;
  }
  final _style = context.value<ButtonStyle>('style');
  if (_style != null) {
    namedArgs[#style] = _style;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    OutlinedButton.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Padding_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  namedArgs[#padding] = context.requireValue<EdgeInsets>('padding');
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Padding.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Page_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    FxPage.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_PageView_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _children = context.children('children');
  namedArgs[#children] = _children;
  final _controller = context.value<PageController>('controller');
  if (_controller != null) {
    namedArgs[#controller] = _controller;
  }
  final _scrollDirection = context.value<Axis>('scrollDirection');
  if (_scrollDirection != null) {
    namedArgs[#scrollDirection] = _scrollDirection;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    PageView.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Positioned_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _left = context.value<double>('left');
  if (_left != null) {
    namedArgs[#left] = _left;
  }
  final _top = context.value<double>('top');
  if (_top != null) {
    namedArgs[#top] = _top;
  }
  final _right = context.value<double>('right');
  if (_right != null) {
    namedArgs[#right] = _right;
  }
  final _bottom = context.value<double>('bottom');
  if (_bottom != null) {
    namedArgs[#bottom] = _bottom;
  }
  final _width = context.value<double>('width');
  if (_width != null) {
    namedArgs[#width] = _width;
  }
  final _height = context.value<double>('height');
  if (_height != null) {
    namedArgs[#height] = _height;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Positioned.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Row_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _children = context.children('children');
  namedArgs[#children] = _children;
  final _mainAxisAlignment = context.value<MainAxisAlignment>('mainAxisAlignment');
  if (_mainAxisAlignment != null) {
    namedArgs[#mainAxisAlignment] = _mainAxisAlignment;
  }
  final _crossAxisAlignment = context.value<CrossAxisAlignment>('crossAxisAlignment');
  if (_crossAxisAlignment != null) {
    namedArgs[#crossAxisAlignment] = _crossAxisAlignment;
  }
  final _mainAxisSize = context.value<MainAxisSize>('mainAxisSize');
  if (_mainAxisSize != null) {
    namedArgs[#mainAxisSize] = _mainAxisSize;
  }
  final _textBaseline = context.value<TextBaseline>('textBaseline');
  if (_textBaseline != null) {
    namedArgs[#textBaseline] = _textBaseline;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Row.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_SafeArea_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  final _minimum = context.value<EdgeInsets>('minimum');
  if (_minimum != null) {
    namedArgs[#minimum] = _minimum;
  }
  final _maintainBottomViewPadding = context.value<bool>('maintainBottomViewPadding');
  if (_maintainBottomViewPadding != null) {
    namedArgs[#maintainBottomViewPadding] = _maintainBottomViewPadding;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    SafeArea.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Scaffold_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _appBar = context.child('appBar') as PreferredSizeWidget?;
  if (_appBar != null) {
    namedArgs[#appBar] = _appBar;
  }
  final _body = context.child('body');
  if (_body != null) {
    namedArgs[#body] = _body;
  }
  final _floatingActionButton = context.child('floatingActionButton');
  if (_floatingActionButton != null) {
    namedArgs[#floatingActionButton] = _floatingActionButton;
  }
  final _floatingActionButtonLocation = context.value<FloatingActionButtonLocation>('floatingActionButtonLocation');
  if (_floatingActionButtonLocation != null) {
    namedArgs[#floatingActionButtonLocation] = _floatingActionButtonLocation;
  }
  final _drawer = context.child('drawer');
  if (_drawer != null) {
    namedArgs[#drawer] = _drawer;
  }
  final _bottomNavigationBar = context.child('bottomNavigationBar');
  if (_bottomNavigationBar != null) {
    namedArgs[#bottomNavigationBar] = _bottomNavigationBar;
  }
  final _backgroundColor = context.value<Color>('backgroundColor');
  if (_backgroundColor != null) {
    namedArgs[#backgroundColor] = _backgroundColor;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Scaffold.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_SingleChildScrollView_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  final _scrollDirection = context.value<Axis>('scrollDirection');
  if (_scrollDirection != null) {
    namedArgs[#scrollDirection] = _scrollDirection;
  }
  final _padding = context.value<EdgeInsets>('padding');
  if (_padding != null) {
    namedArgs[#padding] = _padding;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    SingleChildScrollView.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_SizedBox_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _width = context.value<double>('width');
  if (_width != null) {
    namedArgs[#width] = _width;
  }
  final _height = context.value<double>('height');
  if (_height != null) {
    namedArgs[#height] = _height;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    SizedBox.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Slider_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  namedArgs[#value] = context.requireValue<double>('value');
  final _min = context.value<double>('min');
  if (_min != null) {
    namedArgs[#min] = _min;
  }
  final _max = context.value<double>('max');
  if (_max != null) {
    namedArgs[#max] = _max;
  }
  final _divisions = context.value<int>('divisions');
  if (_divisions != null) {
    namedArgs[#divisions] = _divisions;
  }
  final _label = context.value<String>('label');
  if (_label != null) {
    namedArgs[#label] = _label;
  }
  namedArgs[#onChanged] = context.requireValue<ValueChanged<double>>('onChanged');
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Slider.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Spacer_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _flex = context.value<int>('flex');
  if (_flex != null) {
    namedArgs[#flex] = _flex;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Spacer.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Stack_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _children = context.children('children');
  namedArgs[#children] = _children;
  final _alignment = context.value<AlignmentGeometry>('alignment');
  if (_alignment != null) {
    namedArgs[#alignment] = _alignment;
  }
  final _fit = context.value<StackFit>('fit');
  if (_fit != null) {
    namedArgs[#fit] = _fit;
  }
  final _clipBehavior = context.value<Clip>('clipBehavior');
  if (_clipBehavior != null) {
    namedArgs[#clipBehavior] = _clipBehavior;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Stack.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Switch_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  namedArgs[#value] = context.requireValue<bool>('value');
  namedArgs[#onChanged] = context.requireValue<ValueChanged<bool>>('onChanged');
  final _activeColor = context.value<Color>('activeColor');
  if (_activeColor != null) {
    namedArgs[#activeColor] = _activeColor;
  }
  final _inactiveThumbColor = context.value<Color>('inactiveThumbColor');
  if (_inactiveThumbColor != null) {
    namedArgs[#inactiveThumbColor] = _inactiveThumbColor;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Switch.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Text_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  while (positionalArgs.length <= 0) {
    positionalArgs.add(null);
  }
  positionalArgs[0] = context.requireValue<String>('data');
  final _style = context.value<TextStyle>('style');
  if (_style != null) {
    namedArgs[#style] = _style;
  }
  final _textAlign = context.value<TextAlign>('textAlign');
  if (_textAlign != null) {
    namedArgs[#textAlign] = _textAlign;
  }
  final _maxLines = context.value<int>('maxLines');
  if (_maxLines != null) {
    namedArgs[#maxLines] = _maxLines;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Text.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_TextButton_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _onPressed = context.value<VoidCallback>('onPressed');
  if (_onPressed != null) {
    namedArgs[#onPressed] = _onPressed;
  }
  final _onLongPress = context.value<VoidCallback>('onLongPress');
  if (_onLongPress != null) {
    namedArgs[#onLongPress] = _onLongPress;
  }
  final _style = context.value<ButtonStyle>('style');
  if (_style != null) {
    namedArgs[#style] = _style;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    TextButton.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_TextField_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _controller = context.value<TextEditingController>('controller');
  if (_controller != null) {
    namedArgs[#controller] = _controller;
  }
  final _decoration = context.value<InputDecoration>('decoration');
  if (_decoration != null) {
    namedArgs[#decoration] = _decoration;
  }
  final _keyboardType = context.value<TextInputType>('keyboardType');
  if (_keyboardType != null) {
    namedArgs[#keyboardType] = _keyboardType;
  }
  final _obscureText = context.value<bool>('obscureText');
  if (_obscureText != null) {
    namedArgs[#obscureText] = _obscureText;
  }
  final _enabled = context.value<bool>('enabled');
  if (_enabled != null) {
    namedArgs[#enabled] = _enabled;
  }
  final _onChanged = context.value<ValueChanged<String>>('onChanged');
  if (_onChanged != null) {
    namedArgs[#onChanged] = _onChanged;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    TextField.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Visibility_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  namedArgs[#visible] = context.requireValue<bool>('visible');
  final _replacement = context.child('replacement');
  if (_replacement != null) {
    namedArgs[#replacement] = _replacement;
  }
  final _child = context.child('child');
  if (_child != null) {
    namedArgs[#child] = _child;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Visibility.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

Widget _buildurn_flutter_Wrap_748218159(RuntimeBuildContext context) {
  final namedArgs = <Symbol, dynamic>{};
  final positionalArgs = <dynamic>[];
  final _children = context.children('children');
  namedArgs[#children] = _children;
  final _spacing = context.value<double>('spacing');
  if (_spacing != null) {
    namedArgs[#spacing] = _spacing;
  }
  final _runSpacing = context.value<double>('runSpacing');
  if (_runSpacing != null) {
    namedArgs[#runSpacing] = _runSpacing;
  }
  final _alignment = context.value<WrapAlignment>('alignment');
  if (_alignment != null) {
    namedArgs[#alignment] = _alignment;
  }
  final _direction = context.value<Axis>('direction');
  if (_direction != null) {
    namedArgs[#direction] = _direction;
  }
  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {
    positionalArgs.removeLast();
  }
  return Function.apply(
    Wrap.new,
    positionalArgs,
    namedArgs,
  ) as Widget;
}

