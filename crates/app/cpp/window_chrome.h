#pragma once

#include <QtQml/QQmlApplicationEngine>

// Hides the title text of the main window when its content runs under the title bar
// (Qt::ExpandedClientAreaHint): the title bar then shows only its buttons.
void hyperbox_app_hide_window_title(QQmlApplicationEngine &engine);

// What a double click on the title bar does, from System Settings › Desktop & Dock:
// 0 nothing, 1 zoom, 2 minimize.
int hyperbox_app_title_bar_double_click();
