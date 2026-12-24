import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
  ];

  /// The application title
  ///
  /// In en, this message translates to:
  /// **'SGI'**
  String get appTitle;

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navTasks.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get navTasks;

  /// No description provided for @navProjects.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get navProjects;

  /// No description provided for @navGoals.
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get navGoals;

  /// No description provided for @navNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get navNotes;

  /// No description provided for @navDiary.
  ///
  /// In en, this message translates to:
  /// **'Diary'**
  String get navDiary;

  /// No description provided for @task.
  ///
  /// In en, this message translates to:
  /// **'Task'**
  String get task;

  /// No description provided for @tasks.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get tasks;

  /// No description provided for @project.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get project;

  /// No description provided for @projects.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get projects;

  /// No description provided for @goal.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get goal;

  /// No description provided for @goals.
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get goals;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @tag.
  ///
  /// In en, this message translates to:
  /// **'Tag'**
  String get tag;

  /// No description provided for @tags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @createTask.
  ///
  /// In en, this message translates to:
  /// **'New Task'**
  String get createTask;

  /// No description provided for @createProject.
  ///
  /// In en, this message translates to:
  /// **'New Project'**
  String get createProject;

  /// No description provided for @createGoal.
  ///
  /// In en, this message translates to:
  /// **'New Goal'**
  String get createGoal;

  /// No description provided for @createNote.
  ///
  /// In en, this message translates to:
  /// **'New Note'**
  String get createNote;

  /// No description provided for @editTask.
  ///
  /// In en, this message translates to:
  /// **'Edit Task'**
  String get editTask;

  /// No description provided for @editProject.
  ///
  /// In en, this message translates to:
  /// **'Edit Project'**
  String get editProject;

  /// No description provided for @editGoal.
  ///
  /// In en, this message translates to:
  /// **'Edit Goal'**
  String get editGoal;

  /// No description provided for @editNote.
  ///
  /// In en, this message translates to:
  /// **'Edit Note'**
  String get editNote;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchTasks.
  ///
  /// In en, this message translates to:
  /// **'Search tasks...'**
  String get searchTasks;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @generalProgress.
  ///
  /// In en, this message translates to:
  /// **'Overall progress'**
  String get generalProgress;

  /// No description provided for @projectsGlobalProgress.
  ///
  /// In en, this message translates to:
  /// **'Your overall progress'**
  String get projectsGlobalProgress;

  /// No description provided for @projectsAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get projectsAll;

  /// No description provided for @projectsActiveCount.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get projectsActiveCount;

  /// No description provided for @projectsPausedCount.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get projectsPausedCount;

  /// No description provided for @projectsCompletedCount.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get projectsCompletedCount;

  /// No description provided for @projectsSecondaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Your projects'**
  String get projectsSecondaryTitle;

  /// No description provided for @projectsViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get projectsViewAll;

  /// No description provided for @projectsShowLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get projectsShowLess;

  /// No description provided for @projectsFilterEmpty.
  ///
  /// In en, this message translates to:
  /// **'No projects in this status'**
  String get projectsFilterEmpty;

  /// No description provided for @projectPlanned.
  ///
  /// In en, this message translates to:
  /// **'Planned'**
  String get projectPlanned;

  /// No description provided for @projectTasksLabel.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get projectTasksLabel;

  /// No description provided for @projectTargetDate.
  ///
  /// In en, this message translates to:
  /// **'Target date'**
  String get projectTargetDate;

  /// No description provided for @projectLinkedGoal.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get projectLinkedGoal;

  /// No description provided for @allCaughtUp.
  ///
  /// In en, this message translates to:
  /// **'No pending tasks'**
  String get allCaughtUp;

  /// No description provided for @allCaughtUpMessage.
  ///
  /// In en, this message translates to:
  /// **'Your task list is up to date.'**
  String get allCaughtUpMessage;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statusPending;

  /// No description provided for @statusInProgress.
  ///
  /// In en, this message translates to:
  /// **'In Progress'**
  String get statusInProgress;

  /// No description provided for @statusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get statusCompleted;

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @priorityLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get priorityLow;

  /// No description provided for @priorityMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get priorityMedium;

  /// No description provided for @priorityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get priorityHigh;

  /// No description provided for @priorityUrgent.
  ///
  /// In en, this message translates to:
  /// **'Urgent'**
  String get priorityUrgent;

  /// No description provided for @dueDate.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get dueDate;

  /// No description provided for @noDueDate.
  ///
  /// In en, this message translates to:
  /// **'No date'**
  String get noDueDate;

  /// No description provided for @noProject.
  ///
  /// In en, this message translates to:
  /// **'No project'**
  String get noProject;

  /// No description provided for @overdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get overdue;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @tomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get tomorrow;

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get thisWeek;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @subtasks.
  ///
  /// In en, this message translates to:
  /// **'Subtasks'**
  String get subtasks;

  /// No description provided for @addSubtask.
  ///
  /// In en, this message translates to:
  /// **'Add subtask'**
  String get addSubtask;

  /// No description provided for @taskCompleted.
  ///
  /// In en, this message translates to:
  /// **'Task completed'**
  String get taskCompleted;

  /// No description provided for @taskCreated.
  ///
  /// In en, this message translates to:
  /// **'Task created'**
  String get taskCreated;

  /// No description provided for @taskDeleted.
  ///
  /// In en, this message translates to:
  /// **'Task deleted'**
  String get taskDeleted;

  /// No description provided for @noteSaved.
  ///
  /// In en, this message translates to:
  /// **'Note saved'**
  String get noteSaved;

  /// No description provided for @noteDeleted.
  ///
  /// In en, this message translates to:
  /// **'Note deleted'**
  String get noteDeleted;

  /// No description provided for @trash.
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get trash;

  /// No description provided for @emptyTrash.
  ///
  /// In en, this message translates to:
  /// **'Empty trash'**
  String get emptyTrash;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @permanentlyDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get permanentlyDelete;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// No description provided for @totalTasks.
  ///
  /// In en, this message translates to:
  /// **'Total tasks'**
  String get totalTasks;

  /// No description provided for @completedTasks.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completedTasks;

  /// No description provided for @pendingTasks.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pendingTasks;

  /// No description provided for @overdueTasks.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get overdueTasks;

  /// No description provided for @activeProjects.
  ///
  /// In en, this message translates to:
  /// **'Active projects'**
  String get activeProjects;

  /// No description provided for @recentNotes.
  ///
  /// In en, this message translates to:
  /// **'Recent notes'**
  String get recentNotes;

  /// No description provided for @noData.
  ///
  /// In en, this message translates to:
  /// **'No data available'**
  String get noData;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @itemCreated.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get itemCreated;

  /// No description provided for @itemUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get itemUpdated;

  /// No description provided for @emptyState.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get emptyState;

  /// No description provided for @emptyStateDescription.
  ///
  /// In en, this message translates to:
  /// **'Start by creating your first item'**
  String get emptyStateDescription;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @errorOccurred.
  ///
  /// In en, this message translates to:
  /// **'An error occurred'**
  String get errorOccurred;

  /// No description provided for @invalidNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid number'**
  String get invalidNumber;

  /// No description provided for @unexpectedError.
  ///
  /// In en, this message translates to:
  /// **'Unexpected error'**
  String get unexpectedError;

  /// No description provided for @sortPriority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get sortPriority;

  /// No description provided for @sortDueDate.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get sortDueDate;

  /// No description provided for @sortCreatedAt.
  ///
  /// In en, this message translates to:
  /// **'Created date'**
  String get sortCreatedAt;

  /// No description provided for @sortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get sortTitle;

  /// No description provided for @sortAlphabetical.
  ///
  /// In en, this message translates to:
  /// **'Alphabetical'**
  String get sortAlphabetical;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @onlyWithDescription.
  ///
  /// In en, this message translates to:
  /// **'With description'**
  String get onlyWithDescription;

  /// No description provided for @onlyWithProject.
  ///
  /// In en, this message translates to:
  /// **'With project'**
  String get onlyWithProject;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @abandoned.
  ///
  /// In en, this message translates to:
  /// **'Abandoned'**
  String get abandoned;

  /// No description provided for @allItems.
  ///
  /// In en, this message translates to:
  /// **'All items'**
  String get allItems;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @objective.
  ///
  /// In en, this message translates to:
  /// **'Objective'**
  String get objective;

  /// No description provided for @metric.
  ///
  /// In en, this message translates to:
  /// **'Metric'**
  String get metric;

  /// No description provided for @horizon.
  ///
  /// In en, this message translates to:
  /// **'Horizon'**
  String get horizon;

  /// No description provided for @color.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// No description provided for @emoji.
  ///
  /// In en, this message translates to:
  /// **'Emoji'**
  String get emoji;

  /// No description provided for @notebook.
  ///
  /// In en, this message translates to:
  /// **'Notebook'**
  String get notebook;

  /// No description provided for @content.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get content;

  /// No description provided for @attachments.
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get attachments;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @dataManagement.
  ///
  /// In en, this message translates to:
  /// **'Data Management'**
  String get dataManagement;

  /// No description provided for @exportData.
  ///
  /// In en, this message translates to:
  /// **'Export backup'**
  String get exportData;

  /// No description provided for @importData.
  ///
  /// In en, this message translates to:
  /// **'Restore backup'**
  String get importData;

  /// No description provided for @clearAllData.
  ///
  /// In en, this message translates to:
  /// **'Clear all data'**
  String get clearAllData;

  /// No description provided for @noTasks.
  ///
  /// In en, this message translates to:
  /// **'No tasks'**
  String get noTasks;

  /// No description provided for @tagColor.
  ///
  /// In en, this message translates to:
  /// **'Tag color'**
  String get tagColor;

  /// No description provided for @tagName.
  ///
  /// In en, this message translates to:
  /// **'Tag name'**
  String get tagName;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No results found'**
  String get noResults;

  /// No description provided for @searchInNotes.
  ///
  /// In en, this message translates to:
  /// **'Search in notes'**
  String get searchInNotes;

  /// No description provided for @searchInProjects.
  ///
  /// In en, this message translates to:
  /// **'Search in projects'**
  String get searchInProjects;

  /// No description provided for @searchInGoals.
  ///
  /// In en, this message translates to:
  /// **'Search in goals'**
  String get searchInGoals;

  /// No description provided for @page.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get page;

  /// No description provided for @quickCapture.
  ///
  /// In en, this message translates to:
  /// **'Quick Capture'**
  String get quickCapture;

  /// No description provided for @statistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statistics;

  /// No description provided for @tasksByStatus.
  ///
  /// In en, this message translates to:
  /// **'Tasks by status'**
  String get tasksByStatus;

  /// No description provided for @projectsProgress.
  ///
  /// In en, this message translates to:
  /// **'Projects progress'**
  String get projectsProgress;

  /// No description provided for @goalsProgress.
  ///
  /// In en, this message translates to:
  /// **'Goals progress'**
  String get goalsProgress;

  /// No description provided for @productivityTrend.
  ///
  /// In en, this message translates to:
  /// **'Productivity trend'**
  String get productivityTrend;

  /// No description provided for @last7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get last7Days;

  /// No description provided for @thisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get thisMonth;

  /// No description provided for @widgets.
  ///
  /// In en, this message translates to:
  /// **'Home widgets'**
  String get widgets;

  /// No description provided for @goalMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get goalMonthly;

  /// No description provided for @goalQuarterly.
  ///
  /// In en, this message translates to:
  /// **'Quarterly'**
  String get goalQuarterly;

  /// No description provided for @goalYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get goalYearly;

  /// No description provided for @goalsFeatured.
  ///
  /// In en, this message translates to:
  /// **'Featured goals'**
  String get goalsFeatured;

  /// No description provided for @goalsOthers.
  ///
  /// In en, this message translates to:
  /// **'Other goals'**
  String get goalsOthers;

  /// No description provided for @goalsMain.
  ///
  /// In en, this message translates to:
  /// **'Main goal'**
  String get goalsMain;

  /// No description provided for @goalsHorizonEmpty.
  ///
  /// In en, this message translates to:
  /// **'No goals in this period yet'**
  String get goalsHorizonEmpty;

  /// No description provided for @goalsOnTrackTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re on the right track!'**
  String get goalsOnTrackTitle;

  /// No description provided for @goalsOnTrackBody.
  ///
  /// In en, this message translates to:
  /// **'You\'ve completed {completed} of {total} goals'**
  String goalsOnTrackBody(int completed, int total);

  /// No description provided for @allYears.
  ///
  /// In en, this message translates to:
  /// **'All years'**
  String get allYears;

  /// No description provided for @allYearsShort.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allYearsShort;

  /// No description provided for @moveToTrashTitle.
  ///
  /// In en, this message translates to:
  /// **'Move to trash'**
  String get moveToTrashTitle;

  /// No description provided for @moveToTrashContent.
  ///
  /// In en, this message translates to:
  /// **'You can restore it from the trash if you change your mind.'**
  String get moveToTrashContent;

  /// No description provided for @sortRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get sortRecent;

  /// No description provided for @goalAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get goalAdd;

  /// No description provided for @goalUpdateProgress.
  ///
  /// In en, this message translates to:
  /// **'Update progress'**
  String get goalUpdateProgress;

  /// No description provided for @goalNameHint.
  ///
  /// In en, this message translates to:
  /// **'Goal name'**
  String get goalNameHint;

  /// No description provided for @goalProgressMetric.
  ///
  /// In en, this message translates to:
  /// **'Progress metric'**
  String get goalProgressMetric;

  /// No description provided for @goalCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get goalCurrent;

  /// No description provided for @goalTarget.
  ///
  /// In en, this message translates to:
  /// **'Target'**
  String get goalTarget;

  /// No description provided for @goalChooseColor.
  ///
  /// In en, this message translates to:
  /// **'Choose color'**
  String get goalChooseColor;

  /// No description provided for @goalLinkedProjects.
  ///
  /// In en, this message translates to:
  /// **'Linked projects'**
  String get goalLinkedProjects;

  /// No description provided for @goalNoLinkedProjects.
  ///
  /// In en, this message translates to:
  /// **'No linked projects'**
  String get goalNoLinkedProjects;

  /// No description provided for @goalNoTagsAvailable.
  ///
  /// In en, this message translates to:
  /// **'No tags available. Create one from Settings.'**
  String get goalNoTagsAvailable;

  /// No description provided for @goalPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get goalPaused;

  /// No description provided for @goalAbandoned.
  ///
  /// In en, this message translates to:
  /// **'Abandoned'**
  String get goalAbandoned;

  /// No description provided for @goalNeedsName.
  ///
  /// In en, this message translates to:
  /// **'Goal needs a name'**
  String get goalNeedsName;

  /// No description provided for @goalNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get goalNotStarted;

  /// No description provided for @goalInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get goalInProgress;

  /// No description provided for @goalCurrentPeriod.
  ///
  /// In en, this message translates to:
  /// **'Current period'**
  String get goalCurrentPeriod;

  /// No description provided for @goalPeriodEndsOn.
  ///
  /// In en, this message translates to:
  /// **'Ends {date}'**
  String goalPeriodEndsOn(String date);

  /// No description provided for @goalExpectedProgress.
  ///
  /// In en, this message translates to:
  /// **'Expected today: {percent}%'**
  String goalExpectedProgress(int percent);

  /// No description provided for @goalBehindSchedule.
  ///
  /// In en, this message translates to:
  /// **'Behind pace'**
  String get goalBehindSchedule;

  /// No description provided for @goalOnTrack.
  ///
  /// In en, this message translates to:
  /// **'On pace'**
  String get goalOnTrack;

  /// No description provided for @goalProgressUpdated.
  ///
  /// In en, this message translates to:
  /// **'Progress updated'**
  String get goalProgressUpdated;

  /// No description provided for @startDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get startDate;

  /// No description provided for @projectPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get projectPause;

  /// No description provided for @projectResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get projectResume;

  /// No description provided for @projectReopen.
  ///
  /// In en, this message translates to:
  /// **'Reopen'**
  String get projectReopen;

  /// No description provided for @projectOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get projectOverdue;

  /// No description provided for @projectDueSoon.
  ///
  /// In en, this message translates to:
  /// **'Due soon'**
  String get projectDueSoon;

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get justNow;

  /// No description provided for @allNotebooks.
  ///
  /// In en, this message translates to:
  /// **'All notebooks'**
  String get allNotebooks;

  /// No description provided for @listView.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get listView;

  /// No description provided for @gridView.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get gridView;

  /// No description provided for @emptyNotes.
  ///
  /// In en, this message translates to:
  /// **'No notes'**
  String get emptyNotes;

  /// No description provided for @emptyNotesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Capture your ideas, references and thoughts'**
  String get emptyNotesSubtitle;

  /// No description provided for @titleRequired.
  ///
  /// In en, this message translates to:
  /// **'Title is required'**
  String get titleRequired;

  /// No description provided for @discardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get discardTitle;

  /// No description provided for @discardContent.
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes. Are you sure you want to leave?'**
  String get discardContent;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @notesDeleted.
  ///
  /// In en, this message translates to:
  /// **'note(s) deleted'**
  String get notesDeleted;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @selectNotebook.
  ///
  /// In en, this message translates to:
  /// **'Select notebook'**
  String get selectNotebook;

  /// No description provided for @moveToNotebook.
  ///
  /// In en, this message translates to:
  /// **'Move to notebook'**
  String get moveToNotebook;

  /// No description provided for @noTags.
  ///
  /// In en, this message translates to:
  /// **'No tags'**
  String get noTags;

  /// No description provided for @createNewTag.
  ///
  /// In en, this message translates to:
  /// **'Create new tag'**
  String get createNewTag;

  /// No description provided for @accept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get accept;

  /// No description provided for @searchNotebook.
  ///
  /// In en, this message translates to:
  /// **'Search notebook...'**
  String get searchNotebook;

  /// No description provided for @newNotebook.
  ///
  /// In en, this message translates to:
  /// **'New notebook...'**
  String get newNotebook;

  /// No description provided for @unscheduled.
  ///
  /// In en, this message translates to:
  /// **'Unscheduled'**
  String get unscheduled;

  /// No description provided for @heatmap.
  ///
  /// In en, this message translates to:
  /// **'Activity heatmap'**
  String get heatmap;

  /// No description provided for @newTaskWithStatus.
  ///
  /// In en, this message translates to:
  /// **'New task · {status}'**
  String newTaskWithStatus(Object status);

  /// No description provided for @onboardingContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get onboardingContinue;

  /// No description provided for @onboardingStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get onboardingStart;

  /// No description provided for @onboardingAccentColor.
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get onboardingAccentColor;

  /// No description provided for @onboardingChooseLanguage.
  ///
  /// In en, this message translates to:
  /// **'Choose your language'**
  String get onboardingChooseLanguage;

  /// No description provided for @onboardingLanguageDesc.
  ///
  /// In en, this message translates to:
  /// **'Select the language in which you want to use the app.'**
  String get onboardingLanguageDesc;

  /// No description provided for @onboardingSpanish.
  ///
  /// In en, this message translates to:
  /// **'Español'**
  String get onboardingSpanish;

  /// No description provided for @onboardingEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get onboardingEnglish;

  /// No description provided for @loadingReady.
  ///
  /// In en, this message translates to:
  /// **'All ready'**
  String get loadingReady;

  /// No description provided for @notificationTaskUpdated.
  ///
  /// In en, this message translates to:
  /// **'Task updated'**
  String get notificationTaskUpdated;

  /// No description provided for @notificationProjectCreated.
  ///
  /// In en, this message translates to:
  /// **'Project created: {title}'**
  String notificationProjectCreated(Object title);

  /// No description provided for @notificationTrashEmptied.
  ///
  /// In en, this message translates to:
  /// **'Trash emptied'**
  String get notificationTrashEmptied;

  /// No description provided for @notificationErrorTaskCreate.
  ///
  /// In en, this message translates to:
  /// **'Error creating task'**
  String get notificationErrorTaskCreate;

  /// No description provided for @notificationErrorTaskUpdate.
  ///
  /// In en, this message translates to:
  /// **'Error updating task'**
  String get notificationErrorTaskUpdate;

  /// No description provided for @notificationErrorTaskToggle.
  ///
  /// In en, this message translates to:
  /// **'Error changing task status'**
  String get notificationErrorTaskToggle;

  /// No description provided for @notificationErrorTaskMove.
  ///
  /// In en, this message translates to:
  /// **'Error moving task'**
  String get notificationErrorTaskMove;

  /// No description provided for @notificationErrorTaskDelete.
  ///
  /// In en, this message translates to:
  /// **'Error deleting task'**
  String get notificationErrorTaskDelete;

  /// No description provided for @notificationErrorTaskRestore.
  ///
  /// In en, this message translates to:
  /// **'Error restoring task'**
  String get notificationErrorTaskRestore;

  /// No description provided for @notificationErrorTaskPermanentDelete.
  ///
  /// In en, this message translates to:
  /// **'Error permanently deleting task'**
  String get notificationErrorTaskPermanentDelete;

  /// No description provided for @weekdayMonday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get weekdayMonday;

  /// No description provided for @weekdayTuesday.
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get weekdayTuesday;

  /// No description provided for @weekdayWednesday.
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get weekdayWednesday;

  /// No description provided for @weekdayThursday.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get weekdayThursday;

  /// No description provided for @weekdayFriday.
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get weekdayFriday;

  /// No description provided for @weekdaySaturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get weekdaySaturday;

  /// No description provided for @weekdaySunday.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get weekdaySunday;

  /// No description provided for @greetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get greetingMorning;

  /// No description provided for @greetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get greetingAfternoon;

  /// No description provided for @greetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get greetingEvening;

  /// No description provided for @dailyIntention.
  ///
  /// In en, this message translates to:
  /// **'Daily intention'**
  String get dailyIntention;

  /// No description provided for @dailyPlanSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save this day. Your changes are still here; please try again.'**
  String get dailyPlanSaveFailed;

  /// No description provided for @weeklyCalendar.
  ///
  /// In en, this message translates to:
  /// **'Weekly Calendar'**
  String get weeklyCalendar;

  /// No description provided for @estimatedHours.
  ///
  /// In en, this message translates to:
  /// **'Estimated hours'**
  String get estimatedHours;

  /// No description provided for @actualHours.
  ///
  /// In en, this message translates to:
  /// **'Actual hours'**
  String get actualHours;

  /// No description provided for @reminderMinutes.
  ///
  /// In en, this message translates to:
  /// **'Reminder (min)'**
  String get reminderMinutes;

  /// No description provided for @titleField.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get titleField;

  /// No description provided for @estimated.
  ///
  /// In en, this message translates to:
  /// **'Estimated'**
  String get estimated;

  /// No description provided for @actual.
  ///
  /// In en, this message translates to:
  /// **'Actual'**
  String get actual;

  /// No description provided for @searchAllTypes.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get searchAllTypes;

  /// No description provided for @searchTypeTask.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get searchTypeTask;

  /// No description provided for @searchTypeProject.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get searchTypeProject;

  /// No description provided for @searchTypeNote.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get searchTypeNote;

  /// No description provided for @searchTypeGoal.
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get searchTypeGoal;

  /// No description provided for @searchTypeDiary.
  ///
  /// In en, this message translates to:
  /// **'Diary'**
  String get searchTypeDiary;

  /// No description provided for @searchTypeEvent.
  ///
  /// In en, this message translates to:
  /// **'Events'**
  String get searchTypeEvent;

  /// No description provided for @searchTypeBook.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get searchTypeBook;

  /// No description provided for @searchTypeMedia.
  ///
  /// In en, this message translates to:
  /// **'TV & Movies'**
  String get searchTypeMedia;

  /// No description provided for @searchTypeGame.
  ///
  /// In en, this message translates to:
  /// **'Games'**
  String get searchTypeGame;

  /// No description provided for @searchTypeTrip.
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get searchTypeTrip;

  /// No description provided for @searchTypeFinance.
  ///
  /// In en, this message translates to:
  /// **'Finance'**
  String get searchTypeFinance;

  /// No description provided for @linkedItems.
  ///
  /// In en, this message translates to:
  /// **'Linked Items'**
  String get linkedItems;

  /// No description provided for @linkedTasks.
  ///
  /// In en, this message translates to:
  /// **'Linked Tasks'**
  String get linkedTasks;

  /// No description provided for @linkedNotes.
  ///
  /// In en, this message translates to:
  /// **'Linked Notes'**
  String get linkedNotes;

  /// No description provided for @linkedGoals.
  ///
  /// In en, this message translates to:
  /// **'Linked Goals'**
  String get linkedGoals;

  /// No description provided for @linkedProjects.
  ///
  /// In en, this message translates to:
  /// **'Linked Projects'**
  String get linkedProjects;

  /// No description provided for @noLinkedItems.
  ///
  /// In en, this message translates to:
  /// **'No linked items'**
  String get noLinkedItems;

  /// No description provided for @linkToGoal.
  ///
  /// In en, this message translates to:
  /// **'Link to goal'**
  String get linkToGoal;

  /// No description provided for @linkNotes.
  ///
  /// In en, this message translates to:
  /// **'Link notes'**
  String get linkNotes;

  /// No description provided for @selectProjects.
  ///
  /// In en, this message translates to:
  /// **'Select projects'**
  String get selectProjects;

  /// No description provided for @unlink.
  ///
  /// In en, this message translates to:
  /// **'Unlink'**
  String get unlink;

  /// No description provided for @settingsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search settings...'**
  String get settingsSearch;

  /// No description provided for @settingsHeroTagline.
  ///
  /// In en, this message translates to:
  /// **'Your space, your way'**
  String get settingsHeroTagline;

  /// No description provided for @settingsNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results'**
  String get settingsNoResults;

  /// No description provided for @settingsNoResultsFor.
  ///
  /// In en, this message translates to:
  /// **'No settings found for \"{query}\"'**
  String settingsNoResultsFor(Object query);

  /// No description provided for @settingsData.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get settingsData;

  /// No description provided for @settingsResetTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset settings'**
  String get settingsResetTitle;

  /// No description provided for @settingsResetDesc.
  ///
  /// In en, this message translates to:
  /// **'Go back to factory configuration'**
  String get settingsResetDesc;

  /// No description provided for @settingsResetConfirm.
  ///
  /// In en, this message translates to:
  /// **'All saved preferences (theme, colors, notifications, etc.) will be cleared. Your data will not be affected.'**
  String get settingsResetConfirm;

  /// No description provided for @settingsResetSuccess.
  ///
  /// In en, this message translates to:
  /// **'Settings reset'**
  String get settingsResetSuccess;

  /// No description provided for @settingsAboutDesc.
  ///
  /// In en, this message translates to:
  /// **'Your second digital brain to organize tasks, projects, goals and notes.'**
  String get settingsAboutDesc;

  /// No description provided for @settingsAppearanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Theme, colors and typography'**
  String get settingsAppearanceSubtitle;

  /// No description provided for @settingsNotificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage your alerts and reminders'**
  String get settingsNotificationsSubtitle;

  /// No description provided for @settingsWidgetsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Preview the planned home screen widget'**
  String get settingsWidgetsSubtitle;

  /// No description provided for @settingsDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Backups, restore and storage'**
  String get settingsDataSubtitle;

  /// No description provided for @settingsCurrency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get settingsCurrency;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsHapticFeedback.
  ///
  /// In en, this message translates to:
  /// **'Haptic feedback'**
  String get settingsHapticFeedback;

  /// No description provided for @settingsHapticFeedbackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Vibration on interactions'**
  String get settingsHapticFeedbackSubtitle;

  /// No description provided for @settingsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy & Security'**
  String get settingsPrivacy;

  /// No description provided for @settingsCompactMode.
  ///
  /// In en, this message translates to:
  /// **'Compact mode'**
  String get settingsCompactMode;

  /// No description provided for @settingsCompactModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reduces spacing to show more content'**
  String get settingsCompactModeSubtitle;

  /// No description provided for @settingsReduceMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduce animations'**
  String get settingsReduceMotion;

  /// No description provided for @settingsReduceMotionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Minimizes transitions and visual effects'**
  String get settingsReduceMotionSubtitle;

  /// No description provided for @settingsFontSize.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get settingsFontSize;

  /// No description provided for @settingsFontScaleSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get settingsFontScaleSmall;

  /// No description provided for @settingsFontScaleNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get settingsFontScaleNormal;

  /// No description provided for @settingsFontScaleLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get settingsFontScaleLarge;

  /// No description provided for @settingsFontScaleExtraLarge.
  ///
  /// In en, this message translates to:
  /// **'Extra large'**
  String get settingsFontScaleExtraLarge;

  /// No description provided for @settingsSectionTheme.
  ///
  /// In en, this message translates to:
  /// **'THEME'**
  String get settingsSectionTheme;

  /// No description provided for @settingsSectionAccent.
  ///
  /// In en, this message translates to:
  /// **'ACCENT COLOR'**
  String get settingsSectionAccent;

  /// No description provided for @settingsSectionLayout.
  ///
  /// In en, this message translates to:
  /// **'LAYOUT'**
  String get settingsSectionLayout;

  /// No description provided for @settingsSectionFontScale.
  ///
  /// In en, this message translates to:
  /// **'FONT SCALE'**
  String get settingsSectionFontScale;

  /// No description provided for @settingsSectionPreview.
  ///
  /// In en, this message translates to:
  /// **'PREVIEW'**
  String get settingsSectionPreview;

  /// No description provided for @settingsPrivacySecurity.
  ///
  /// In en, this message translates to:
  /// **'Privacy & Security'**
  String get settingsPrivacySecurity;

  /// No description provided for @settingsInfoSupport.
  ///
  /// In en, this message translates to:
  /// **'Info & Support'**
  String get settingsInfoSupport;

  /// No description provided for @settingsLockTimeout.
  ///
  /// In en, this message translates to:
  /// **'Lock timeout'**
  String get settingsLockTimeout;

  /// No description provided for @settingsLockAfter.
  ///
  /// In en, this message translates to:
  /// **'Lock after'**
  String get settingsLockAfter;

  /// No description provided for @settingsImmediately.
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get settingsImmediately;

  /// No description provided for @progress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get progress;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsAboutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Version, licenses and credits'**
  String get settingsAboutSubtitle;

  /// No description provided for @sectionMainMenu.
  ///
  /// In en, this message translates to:
  /// **'Main menu'**
  String get sectionMainMenu;

  /// No description provided for @sectionPlanning.
  ///
  /// In en, this message translates to:
  /// **'Planning'**
  String get sectionPlanning;

  /// No description provided for @dailySummary.
  ///
  /// In en, this message translates to:
  /// **'Daily summary'**
  String get dailySummary;

  /// No description provided for @dailySummaryTime.
  ///
  /// In en, this message translates to:
  /// **'Notification time'**
  String get dailySummaryTime;

  /// No description provided for @dailySummaryTimezone.
  ///
  /// In en, this message translates to:
  /// **'Timezone'**
  String get dailySummaryTimezone;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @diary.
  ///
  /// In en, this message translates to:
  /// **'Diary'**
  String get diary;

  /// No description provided for @diaryNewEntry.
  ///
  /// In en, this message translates to:
  /// **'New entry'**
  String get diaryNewEntry;

  /// No description provided for @diaryEditEntry.
  ///
  /// In en, this message translates to:
  /// **'Edit entry'**
  String get diaryEditEntry;

  /// No description provided for @diaryViewYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get diaryViewYear;

  /// No description provided for @diaryViewMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get diaryViewMonth;

  /// No description provided for @diaryViewWeek.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get diaryViewWeek;

  /// No description provided for @diaryWriteHere.
  ///
  /// In en, this message translates to:
  /// **'Write your thoughts here...'**
  String get diaryWriteHere;

  /// No description provided for @diaryEntryDeleted.
  ///
  /// In en, this message translates to:
  /// **'Entry deleted'**
  String get diaryEntryDeleted;

  /// No description provided for @diaryEntrySaved.
  ///
  /// In en, this message translates to:
  /// **'Entry saved'**
  String get diaryEntrySaved;

  /// No description provided for @diaryDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this entry?'**
  String get diaryDeleteConfirm;

  /// No description provided for @diaryDeleteConfirmMsg.
  ///
  /// In en, this message translates to:
  /// **'This action cannot be undone.'**
  String get diaryDeleteConfirmMsg;

  /// No description provided for @diaryUnsavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get diaryUnsavedTitle;

  /// No description provided for @diaryUnsavedMsg.
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes. Are you sure you want to leave?'**
  String get diaryUnsavedMsg;

  /// No description provided for @diaryKeepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get diaryKeepEditing;

  /// No description provided for @diarySaveAndExit.
  ///
  /// In en, this message translates to:
  /// **'Save and exit'**
  String get diarySaveAndExit;

  /// No description provided for @diaryDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get diaryDiscard;

  /// No description provided for @diarySaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get diarySaved;

  /// No description provided for @diaryUnsaved.
  ///
  /// In en, this message translates to:
  /// **'Unsaved'**
  String get diaryUnsaved;

  /// No description provided for @diaryHowFeel.
  ///
  /// In en, this message translates to:
  /// **'How are you feeling?'**
  String get diaryHowFeel;

  /// No description provided for @diaryRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get diaryRating;

  /// No description provided for @diaryWords.
  ///
  /// In en, this message translates to:
  /// **'{count} words'**
  String diaryWords(Object count);

  /// No description provided for @diaryCharacters.
  ///
  /// In en, this message translates to:
  /// **'{count} characters'**
  String diaryCharacters(Object count);

  /// No description provided for @diarySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search entries...'**
  String get diarySearchHint;

  /// No description provided for @diaryEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Write your thoughts, ideas and memories'**
  String get diaryEmptySubtitle;

  /// No description provided for @diaryTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Title...'**
  String get diaryTitleHint;

  /// No description provided for @diaryDeleteEntryTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete entry'**
  String get diaryDeleteEntryTitle;

  /// No description provided for @diaryAllTags.
  ///
  /// In en, this message translates to:
  /// **'All tags'**
  String get diaryAllTags;

  /// No description provided for @diaryPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get diaryPinned;

  /// No description provided for @diaryWordGoalSet.
  ///
  /// In en, this message translates to:
  /// **'Set daily goal'**
  String get diaryWordGoalSet;

  /// No description provided for @diaryWordGoalHint.
  ///
  /// In en, this message translates to:
  /// **'Words per day goal'**
  String get diaryWordGoalHint;

  /// No description provided for @diaryAddImage.
  ///
  /// In en, this message translates to:
  /// **'Add image'**
  String get diaryAddImage;

  /// No description provided for @diaryRemoveImage.
  ///
  /// In en, this message translates to:
  /// **'Remove image'**
  String get diaryRemoveImage;

  /// No description provided for @diaryExportPDF.
  ///
  /// In en, this message translates to:
  /// **'Export as PDF'**
  String get diaryExportPDF;

  /// No description provided for @diaryExportMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Export as Markdown'**
  String get diaryExportMarkdown;

  /// No description provided for @diaryExportJSON.
  ///
  /// In en, this message translates to:
  /// **'Export as JSON'**
  String get diaryExportJSON;

  /// No description provided for @diaryExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Export completed'**
  String get diaryExportSuccess;

  /// No description provided for @diaryExportError.
  ///
  /// In en, this message translates to:
  /// **'Export error'**
  String get diaryExportError;

  /// No description provided for @diaryTemplates.
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get diaryTemplates;

  /// No description provided for @diaryTemplateFree.
  ///
  /// In en, this message translates to:
  /// **'Free writing'**
  String get diaryTemplateFree;

  /// No description provided for @diaryTemplateGratitude.
  ///
  /// In en, this message translates to:
  /// **'Gratitude journal'**
  String get diaryTemplateGratitude;

  /// No description provided for @diaryTemplateReflection.
  ///
  /// In en, this message translates to:
  /// **'Daily reflection'**
  String get diaryTemplateReflection;

  /// No description provided for @diaryTemplateDream.
  ///
  /// In en, this message translates to:
  /// **'Dream journal'**
  String get diaryTemplateDream;

  /// No description provided for @diaryTemplateMeeting.
  ///
  /// In en, this message translates to:
  /// **'Meeting notes'**
  String get diaryTemplateMeeting;

  /// No description provided for @diaryTemplateFreeHint.
  ///
  /// In en, this message translates to:
  /// **'Write whatever comes to mind...'**
  String get diaryTemplateFreeHint;

  /// No description provided for @diaryTemplateGratitudeHint.
  ///
  /// In en, this message translates to:
  /// **'What are you grateful for today?'**
  String get diaryTemplateGratitudeHint;

  /// No description provided for @diaryTemplateReflectionHint.
  ///
  /// In en, this message translates to:
  /// **'What went well? What can I improve?'**
  String get diaryTemplateReflectionHint;

  /// No description provided for @diaryTemplateDreamHint.
  ///
  /// In en, this message translates to:
  /// **'Describe your dream...'**
  String get diaryTemplateDreamHint;

  /// No description provided for @diaryTemplateMeetingHint.
  ///
  /// In en, this message translates to:
  /// **'Meeting topic, attendees, agreements...'**
  String get diaryTemplateMeetingHint;

  /// No description provided for @diaryTemplateMood.
  ///
  /// In en, this message translates to:
  /// **'Mood tracker'**
  String get diaryTemplateMood;

  /// No description provided for @diaryTemplateMoodHint.
  ///
  /// In en, this message translates to:
  /// **'How are you feeling today and why?'**
  String get diaryTemplateMoodHint;

  /// No description provided for @diaryTemplateIdea.
  ///
  /// In en, this message translates to:
  /// **'Idea capture'**
  String get diaryTemplateIdea;

  /// No description provided for @diaryTemplateIdeaHint.
  ///
  /// In en, this message translates to:
  /// **'A new idea, project or inspiration'**
  String get diaryTemplateIdeaHint;

  /// No description provided for @diaryTemplateWeek.
  ///
  /// In en, this message translates to:
  /// **'Weekly review'**
  String get diaryTemplateWeek;

  /// No description provided for @diaryTemplateWeekHint.
  ///
  /// In en, this message translates to:
  /// **'Reflect on your week and plan the next one'**
  String get diaryTemplateWeekHint;

  /// No description provided for @diaryTemplateGratitudeBody.
  ///
  /// In en, this message translates to:
  /// **'## What I am grateful for today…\n\n1.  \n2.  \n3.  \n\n## What made this day special?\n\n \n\n## Who could I thank today?\n\n \n\n## What moment made me smile?\n\n \n'**
  String get diaryTemplateGratitudeBody;

  /// No description provided for @diaryTemplateReflectionBody.
  ///
  /// In en, this message translates to:
  /// **'## What went well today?\n\n-  \n-  \n-  \n\n## What can I improve?\n\n-  \n-  \n\n## What did I learn today?\n\n \n\n## My 3 priorities for tomorrow\n\n1.  \n2.  \n3.  \n'**
  String get diaryTemplateReflectionBody;

  /// No description provided for @diaryTemplateDreamBody.
  ///
  /// In en, this message translates to:
  /// **'## What did I dream?\n\n \n\n## What emotions did I feel in the dream?\n\n \n\n## Were there people I know? Who?\n\n \n\n## How did I feel when I woke up?\n\n \n\n## Possible interpretation or connection to my life\n\n \n'**
  String get diaryTemplateDreamBody;

  /// No description provided for @diaryTemplateMeetingBody.
  ///
  /// In en, this message translates to:
  /// **'## Overview\n\n**Topic:**  \n\n**Date:**  \n\n**Attendees:**  \n\n## Discussion points\n\n1.  \n2.  \n3.  \n\n## Agreements and decisions\n\n-  \n-  \n\n## Next steps\n\n- [ ]  \n- [ ]  \n- [ ]  \n\n## Additional notes\n\n \n'**
  String get diaryTemplateMeetingBody;

  /// No description provided for @diaryTemplateMoodBody.
  ///
  /// In en, this message translates to:
  /// **'## How do I feel today?\n\n \n\n## Why do I feel this way?\n\n \n\n## What can I do to improve my mood?\n\n \n\n## Something positive that happened today\n\n \n'**
  String get diaryTemplateMoodBody;

  /// No description provided for @diaryTemplateIdeaBody.
  ///
  /// In en, this message translates to:
  /// **'## What is the idea?\n\n \n\n## Why is it important?\n\n \n\n## What resources do I need?\n\n \n\n## First steps to make it happen\n\n1.  \n2.  \n3.  \n\n## Who else could be involved?\n\n \n'**
  String get diaryTemplateIdeaBody;

  /// No description provided for @diaryTemplateWeekBody.
  ///
  /// In en, this message translates to:
  /// **'## Week summary\n\n**Three things I achieved:**\n1.  \n2.  \n3.  \n\n**The best moment of the week:**  \n\n**The biggest challenge:**  \n\n**What I learned this week:**  \n\n**Something I would like to improve next week:**  \n\n**My intentions for next week:**\n-  \n-  \n-  \n'**
  String get diaryTemplateWeekBody;

  /// No description provided for @diaryPromptMorning.
  ///
  /// In en, this message translates to:
  /// **'What is your intention for today?'**
  String get diaryPromptMorning;

  /// No description provided for @diaryTapToCreate.
  ///
  /// In en, this message translates to:
  /// **'Tap to create entry'**
  String get diaryTapToCreate;

  /// No description provided for @diaryNoEntriesDay.
  ///
  /// In en, this message translates to:
  /// **'No entries this day'**
  String get diaryNoEntriesDay;

  /// No description provided for @diaryEntrySingular.
  ///
  /// In en, this message translates to:
  /// **'entry'**
  String get diaryEntrySingular;

  /// No description provided for @diaryEntryPlural.
  ///
  /// In en, this message translates to:
  /// **'entries'**
  String get diaryEntryPlural;

  /// No description provided for @navFinance.
  ///
  /// In en, this message translates to:
  /// **'Finance'**
  String get navFinance;

  /// No description provided for @financeTitle.
  ///
  /// In en, this message translates to:
  /// **'Finance'**
  String get financeTitle;

  /// No description provided for @financeReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Finance report'**
  String get financeReportTitle;

  /// No description provided for @financeIncome.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get financeIncome;

  /// No description provided for @financeExpense.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get financeExpense;

  /// No description provided for @financeNewTransaction.
  ///
  /// In en, this message translates to:
  /// **'New transaction'**
  String get financeNewTransaction;

  /// No description provided for @financeEditTransaction.
  ///
  /// In en, this message translates to:
  /// **'Edit transaction'**
  String get financeEditTransaction;

  /// No description provided for @financeTransactionDetails.
  ///
  /// In en, this message translates to:
  /// **'Transaction details'**
  String get financeTransactionDetails;

  /// No description provided for @financeAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get financeAmount;

  /// No description provided for @financeDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get financeDescription;

  /// No description provided for @financeCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get financeCategory;

  /// No description provided for @financeDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get financeDate;

  /// No description provided for @financeNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get financeNotes;

  /// No description provided for @financeAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get financeAdd;

  /// No description provided for @financeUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get financeUpdate;

  /// No description provided for @financeNoTransactions.
  ///
  /// In en, this message translates to:
  /// **'No transactions'**
  String get financeNoTransactions;

  /// No description provided for @financeDaily.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get financeDaily;

  /// No description provided for @financeMonthly.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get financeMonthly;

  /// No description provided for @financeYearly.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get financeYearly;

  /// No description provided for @financeExpensesByCategory.
  ///
  /// In en, this message translates to:
  /// **'Expenses by category'**
  String get financeExpensesByCategory;

  /// No description provided for @financeTransactions.
  ///
  /// In en, this message translates to:
  /// **'Transactions'**
  String get financeTransactions;

  /// No description provided for @financeEvolution.
  ///
  /// In en, this message translates to:
  /// **'Monthly evolution'**
  String get financeEvolution;

  /// No description provided for @financeSeeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get financeSeeAll;

  /// No description provided for @financeConfigure.
  ///
  /// In en, this message translates to:
  /// **'Configure'**
  String get financeConfigure;

  /// No description provided for @navTrips.
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get navTrips;

  /// No description provided for @trip.
  ///
  /// In en, this message translates to:
  /// **'Trip'**
  String get trip;

  /// No description provided for @trips.
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get trips;

  /// No description provided for @createTrip.
  ///
  /// In en, this message translates to:
  /// **'New Trip'**
  String get createTrip;

  /// No description provided for @editTrip.
  ///
  /// In en, this message translates to:
  /// **'Edit Trip'**
  String get editTrip;

  /// No description provided for @tripDestination.
  ///
  /// In en, this message translates to:
  /// **'Destination'**
  String get tripDestination;

  /// No description provided for @tripStartDate.
  ///
  /// In en, this message translates to:
  /// **'Start Date'**
  String get tripStartDate;

  /// No description provided for @tripEndDate.
  ///
  /// In en, this message translates to:
  /// **'End Date'**
  String get tripEndDate;

  /// No description provided for @tripCompanion.
  ///
  /// In en, this message translates to:
  /// **'Companion'**
  String get tripCompanion;

  /// No description provided for @tripRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get tripRating;

  /// No description provided for @tripNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get tripNotes;

  /// No description provided for @tripUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming Trips'**
  String get tripUpcoming;

  /// No description provided for @tripHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get tripHistory;

  /// No description provided for @tripNoUpcoming.
  ///
  /// In en, this message translates to:
  /// **'No trips planned'**
  String get tripNoUpcoming;

  /// No description provided for @tripNoHistory.
  ///
  /// In en, this message translates to:
  /// **'No past trips'**
  String get tripNoHistory;

  /// No description provided for @tripStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get tripStatusPending;

  /// No description provided for @tripStatusInProgress.
  ///
  /// In en, this message translates to:
  /// **'In Progress'**
  String get tripStatusInProgress;

  /// No description provided for @tripStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get tripStatusCompleted;

  /// No description provided for @tripStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get tripStatusCancelled;

  /// No description provided for @tripPhotos.
  ///
  /// In en, this message translates to:
  /// **'Place photos'**
  String get tripPhotos;

  /// No description provided for @tripDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this trip?'**
  String get tripDeleteConfirm;

  /// No description provided for @tripDeleteConfirmMsg.
  ///
  /// In en, this message translates to:
  /// **'This action cannot be undone.'**
  String get tripDeleteConfirmMsg;

  /// No description provided for @tripDeleted.
  ///
  /// In en, this message translates to:
  /// **'Trip deleted'**
  String get tripDeleted;

  /// No description provided for @tripOpenInMaps.
  ///
  /// In en, this message translates to:
  /// **'Open in Google Maps'**
  String get tripOpenInMaps;

  /// No description provided for @tripUseCurrentLocation.
  ///
  /// In en, this message translates to:
  /// **'Use current location'**
  String get tripUseCurrentLocation;

  /// No description provided for @tripsLocationWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Location off'**
  String get tripsLocationWarningTitle;

  /// No description provided for @tripsLocationWarningBody.
  ///
  /// In en, this message translates to:
  /// **'Turn on device location and allow SGI to use it. The Trips section may not work correctly.'**
  String get tripsLocationWarningBody;

  /// No description provided for @financeSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search transactions...'**
  String get financeSearchHint;

  /// No description provided for @financeAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get financeAll;

  /// No description provided for @financeNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results'**
  String get financeNoResults;

  /// No description provided for @financeNoResultsMsg.
  ///
  /// In en, this message translates to:
  /// **'Try different filters or clear the search'**
  String get financeNoResultsMsg;

  /// No description provided for @financeDeleted.
  ///
  /// In en, this message translates to:
  /// **'Transaction deleted'**
  String get financeDeleted;

  /// No description provided for @financeUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get financeUndo;

  /// No description provided for @financeExport.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get financeExport;

  /// No description provided for @financeExportSuccess.
  ///
  /// In en, this message translates to:
  /// **'File ready to share'**
  String get financeExportSuccess;

  /// No description provided for @financeExportError.
  ///
  /// In en, this message translates to:
  /// **'Could not export the file'**
  String get financeExportError;

  /// No description provided for @financeAnalysis.
  ///
  /// In en, this message translates to:
  /// **'Expense analysis'**
  String get financeAnalysis;

  /// No description provided for @financeAnalysisFor.
  ///
  /// In en, this message translates to:
  /// **'{category} expenses'**
  String financeAnalysisFor(String category);

  /// No description provided for @financeAnalysisTotal.
  ///
  /// In en, this message translates to:
  /// **'Total spent'**
  String get financeAnalysisTotal;

  /// No description provided for @financeAnalysisEmpty.
  ///
  /// In en, this message translates to:
  /// **'No expenses in this period'**
  String get financeAnalysisEmpty;

  /// No description provided for @financeAnalyze.
  ///
  /// In en, this message translates to:
  /// **'Analyze'**
  String get financeAnalyze;

  /// No description provided for @financeMonthlyBudget.
  ///
  /// In en, this message translates to:
  /// **'Monthly budget'**
  String get financeMonthlyBudget;

  /// No description provided for @financePlannedIncome.
  ///
  /// In en, this message translates to:
  /// **'Planned income'**
  String get financePlannedIncome;

  /// No description provided for @financePlannedExpenses.
  ///
  /// In en, this message translates to:
  /// **'Planned expenses'**
  String get financePlannedExpenses;

  /// No description provided for @financeTapToSetBudget.
  ///
  /// In en, this message translates to:
  /// **'Tap to set your budget'**
  String get financeTapToSetBudget;

  /// No description provided for @financeCategoryLimits.
  ///
  /// In en, this message translates to:
  /// **'Limits by category'**
  String get financeCategoryLimits;

  /// No description provided for @financeCategoryLimitsHint.
  ///
  /// In en, this message translates to:
  /// **'Optional. Spending over a limit is highlighted.'**
  String get financeCategoryLimitsHint;

  /// No description provided for @financeLimit.
  ///
  /// In en, this message translates to:
  /// **'Limit'**
  String get financeLimit;

  /// No description provided for @financeOverLimit.
  ///
  /// In en, this message translates to:
  /// **'Over limit'**
  String get financeOverLimit;

  /// No description provided for @financeSaveBudget.
  ///
  /// In en, this message translates to:
  /// **'Save budget'**
  String get financeSaveBudget;

  /// No description provided for @financeManageCategories.
  ///
  /// In en, this message translates to:
  /// **'Manage categories'**
  String get financeManageCategories;

  /// No description provided for @financeEditCategory.
  ///
  /// In en, this message translates to:
  /// **'Edit category'**
  String get financeEditCategory;

  /// No description provided for @financeCategoryName.
  ///
  /// In en, this message translates to:
  /// **'Category name'**
  String get financeCategoryName;

  /// No description provided for @financeAddCategory.
  ///
  /// In en, this message translates to:
  /// **'Add category'**
  String get financeAddCategory;

  /// No description provided for @financeSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get financeSaveChanges;

  /// No description provided for @financeDeleteCategoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete category'**
  String get financeDeleteCategoryTitle;

  /// No description provided for @financeDeleteCategoryMsg.
  ///
  /// In en, this message translates to:
  /// **'The category \"{name}\" will be permanently deleted.'**
  String financeDeleteCategoryMsg(String name);

  /// No description provided for @financeCategoryNameEmpty.
  ///
  /// In en, this message translates to:
  /// **'Name cannot be empty'**
  String get financeCategoryNameEmpty;

  /// No description provided for @financeCategoryExists.
  ///
  /// In en, this message translates to:
  /// **'A category with that name already exists'**
  String get financeCategoryExists;

  /// No description provided for @financeRecurring.
  ///
  /// In en, this message translates to:
  /// **'Recurring'**
  String get financeRecurring;

  /// No description provided for @financeRecurringTransactions.
  ///
  /// In en, this message translates to:
  /// **'Recurring transactions'**
  String get financeRecurringTransactions;

  /// No description provided for @financeNewRecurring.
  ///
  /// In en, this message translates to:
  /// **'New recurring transaction'**
  String get financeNewRecurring;

  /// No description provided for @financeEditRecurring.
  ///
  /// In en, this message translates to:
  /// **'Edit recurring transaction'**
  String get financeEditRecurring;

  /// No description provided for @financeFrequency.
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get financeFrequency;

  /// No description provided for @financeFreqDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get financeFreqDaily;

  /// No description provided for @financeFreqWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get financeFreqWeekly;

  /// No description provided for @financeFreqMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get financeFreqMonthly;

  /// No description provided for @financeFreqYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get financeFreqYearly;

  /// No description provided for @financeRepeatEvery.
  ///
  /// In en, this message translates to:
  /// **'Repeat every'**
  String get financeRepeatEvery;

  /// No description provided for @financePeriodDays.
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get financePeriodDays;

  /// No description provided for @financePeriodWeeks.
  ///
  /// In en, this message translates to:
  /// **'weeks'**
  String get financePeriodWeeks;

  /// No description provided for @financePeriodMonths.
  ///
  /// In en, this message translates to:
  /// **'months'**
  String get financePeriodMonths;

  /// No description provided for @financePeriodYears.
  ///
  /// In en, this message translates to:
  /// **'years'**
  String get financePeriodYears;

  /// No description provided for @financeEndDate.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get financeEndDate;

  /// No description provided for @financeNoEndDate.
  ///
  /// In en, this message translates to:
  /// **'No end date'**
  String get financeNoEndDate;

  /// No description provided for @financeNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get financeNext;

  /// No description provided for @financeNoRecurring.
  ///
  /// In en, this message translates to:
  /// **'No recurring transactions'**
  String get financeNoRecurring;

  /// No description provided for @financeNoRecurringMsg.
  ///
  /// In en, this message translates to:
  /// **'Create templates for expenses that repeat (rent, subscriptions...)'**
  String get financeNoRecurringMsg;

  /// No description provided for @financeRecurringSaved.
  ///
  /// In en, this message translates to:
  /// **'Recurring transaction saved'**
  String get financeRecurringSaved;

  /// No description provided for @financeRecurringDeleted.
  ///
  /// In en, this message translates to:
  /// **'Recurring transaction deleted'**
  String get financeRecurringDeleted;

  /// No description provided for @financePause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get financePause;

  /// No description provided for @financeResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get financeResume;

  /// No description provided for @financeTypeExpense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get financeTypeExpense;

  /// No description provided for @financeTypeIncome.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get financeTypeIncome;

  /// No description provided for @financeSelectCategory.
  ///
  /// In en, this message translates to:
  /// **'Select a category'**
  String get financeSelectCategory;

  /// No description provided for @financeNotesOptional.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get financeNotesOptional;

  /// No description provided for @financeInvalidAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount'**
  String get financeInvalidAmount;

  /// No description provided for @financeClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get financeClearFilters;

  /// No description provided for @financeStartDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get financeStartDate;

  /// No description provided for @newEvent.
  ///
  /// In en, this message translates to:
  /// **'New event'**
  String get newEvent;

  /// No description provided for @editEvent.
  ///
  /// In en, this message translates to:
  /// **'Edit event'**
  String get editEvent;

  /// No description provided for @events.
  ///
  /// In en, this message translates to:
  /// **'Events'**
  String get events;

  /// No description provided for @holidays.
  ///
  /// In en, this message translates to:
  /// **'Holidays'**
  String get holidays;

  /// No description provided for @noActivities.
  ///
  /// In en, this message translates to:
  /// **'No activities'**
  String get noActivities;

  /// No description provided for @longPressToAdd.
  ///
  /// In en, this message translates to:
  /// **'Long press a day to add'**
  String get longPressToAdd;

  /// No description provided for @whatToCreate.
  ///
  /// In en, this message translates to:
  /// **'What do you want to create?'**
  String get whatToCreate;

  /// No description provided for @favoritesOnly.
  ///
  /// In en, this message translates to:
  /// **'Favorites only'**
  String get favoritesOnly;

  /// No description provided for @eventSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search events...'**
  String get eventSearchHint;

  /// No description provided for @filterEvents.
  ///
  /// In en, this message translates to:
  /// **'Filter events'**
  String get filterEvents;

  /// No description provided for @agendaList.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get agendaList;

  /// No description provided for @upcomingEvents.
  ///
  /// In en, this message translates to:
  /// **'Upcoming events'**
  String get upcomingEvents;

  /// No description provided for @noUpcomingEvents.
  ///
  /// In en, this message translates to:
  /// **'No upcoming events'**
  String get noUpcomingEvents;

  /// No description provided for @eventDuplicated.
  ///
  /// In en, this message translates to:
  /// **'Event duplicated'**
  String get eventDuplicated;

  /// No description provided for @openLink.
  ///
  /// In en, this message translates to:
  /// **'Open link'**
  String get openLink;

  /// No description provided for @calendarChangeView.
  ///
  /// In en, this message translates to:
  /// **'Change view'**
  String get calendarChangeView;

  /// No description provided for @recurrenceCountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid number of occurrences'**
  String get recurrenceCountInvalid;

  /// No description provided for @recurrenceEndDateRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose an end date'**
  String get recurrenceEndDateRequired;

  /// No description provided for @recurrenceEndDateInvalid.
  ///
  /// In en, this message translates to:
  /// **'End date must be after the start'**
  String get recurrenceEndDateInvalid;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @author.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get author;

  /// No description provided for @bookTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get bookTitle;

  /// No description provided for @bookPageCount.
  ///
  /// In en, this message translates to:
  /// **'Page count'**
  String get bookPageCount;

  /// No description provided for @bookCurrentPage.
  ///
  /// In en, this message translates to:
  /// **'Current page'**
  String get bookCurrentPage;

  /// No description provided for @seasonCount.
  ///
  /// In en, this message translates to:
  /// **'Seasons'**
  String get seasonCount;

  /// No description provided for @episodeCount.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get episodeCount;

  /// No description provided for @tripDateRangeInvalid.
  ///
  /// In en, this message translates to:
  /// **'The end date cannot be before the start date'**
  String get tripDateRangeInvalid;

  /// No description provided for @eventEndBeforeStart.
  ///
  /// In en, this message translates to:
  /// **'The end cannot be before the start'**
  String get eventEndBeforeStart;

  /// No description provided for @categories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categories;

  /// No description provided for @unknownAuthor.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknownAuthor;

  /// No description provided for @movie.
  ///
  /// In en, this message translates to:
  /// **'Movie'**
  String get movie;

  /// No description provided for @series.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get series;

  /// No description provided for @synopsis.
  ///
  /// In en, this message translates to:
  /// **'Synopsis'**
  String get synopsis;

  /// No description provided for @score.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get score;

  /// No description provided for @genres.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get genres;

  /// No description provided for @mediaStatusWatching.
  ///
  /// In en, this message translates to:
  /// **'Watching'**
  String get mediaStatusWatching;

  /// No description provided for @mediaStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get mediaStatusCompleted;

  /// No description provided for @mediaStatusPlanned.
  ///
  /// In en, this message translates to:
  /// **'Plan to watch'**
  String get mediaStatusPlanned;

  /// No description provided for @mediaStatusDropped.
  ///
  /// In en, this message translates to:
  /// **'Dropped'**
  String get mediaStatusDropped;

  /// No description provided for @gameStatusPlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing'**
  String get gameStatusPlaying;

  /// No description provided for @gameStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get gameStatusCompleted;

  /// No description provided for @gameStatusPlanned.
  ///
  /// In en, this message translates to:
  /// **'Wishlist'**
  String get gameStatusPlanned;

  /// No description provided for @gameStatusDropped.
  ///
  /// In en, this message translates to:
  /// **'Dropped'**
  String get gameStatusDropped;

  /// No description provided for @gamePlatforms.
  ///
  /// In en, this message translates to:
  /// **'Platforms'**
  String get gamePlatforms;

  /// No description provided for @gamePlatformRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one platform'**
  String get gamePlatformRequired;

  /// No description provided for @game.
  ///
  /// In en, this message translates to:
  /// **'Game'**
  String get game;

  /// No description provided for @bookStatusReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get bookStatusReading;

  /// No description provided for @bookStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get bookStatusCompleted;

  /// No description provided for @bookStatusDropped.
  ///
  /// In en, this message translates to:
  /// **'Dropped'**
  String get bookStatusDropped;

  /// No description provided for @noContent.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get noContent;

  /// No description provided for @emptyMediaSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add movies and series to get started'**
  String get emptyMediaSubtitle;

  /// No description provided for @emptyGamesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add video games to get started'**
  String get emptyGamesSubtitle;

  /// No description provided for @emptyBooksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add books to get started'**
  String get emptyBooksSubtitle;

  /// No description provided for @wantToRead.
  ///
  /// In en, this message translates to:
  /// **'Want to read'**
  String get wantToRead;

  /// No description provided for @statusPaused.
  ///
  /// In en, this message translates to:
  /// **'On hold'**
  String get statusPaused;

  /// No description provided for @myNotes.
  ///
  /// In en, this message translates to:
  /// **'My notes'**
  String get myNotes;

  /// No description provided for @myRating.
  ///
  /// In en, this message translates to:
  /// **'My rating'**
  String get myRating;

  /// No description provided for @notRated.
  ///
  /// In en, this message translates to:
  /// **'Not rated'**
  String get notRated;

  /// No description provided for @readingProgress.
  ///
  /// In en, this message translates to:
  /// **'Reading progress'**
  String get readingProgress;

  /// No description provided for @searchMediaHint.
  ///
  /// In en, this message translates to:
  /// **'Search movies and series...'**
  String get searchMediaHint;

  /// No description provided for @searchNotificationsHint.
  ///
  /// In en, this message translates to:
  /// **'Search announcements...'**
  String get searchNotificationsHint;

  /// No description provided for @searchGamesHint.
  ///
  /// In en, this message translates to:
  /// **'Search your games...'**
  String get searchGamesHint;

  /// No description provided for @personalRating.
  ///
  /// In en, this message translates to:
  /// **'Personal rating'**
  String get personalRating;

  /// No description provided for @yourImpressions.
  ///
  /// In en, this message translates to:
  /// **'Your thoughts...'**
  String get yourImpressions;

  /// No description provided for @searchMediaEmpty.
  ///
  /// In en, this message translates to:
  /// **'Search for a movie or series'**
  String get searchMediaEmpty;

  /// No description provided for @searchGamesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Search for a game'**
  String get searchGamesEmpty;

  /// No description provided for @editBook.
  ///
  /// In en, this message translates to:
  /// **'Edit book'**
  String get editBook;

  /// No description provided for @searchOpenLibrary.
  ///
  /// In en, this message translates to:
  /// **'Search books or authors...'**
  String get searchOpenLibrary;

  /// No description provided for @loadMoreResults.
  ///
  /// In en, this message translates to:
  /// **'Load more results'**
  String get loadMoreResults;

  /// No description provided for @searchBookEmpty.
  ///
  /// In en, this message translates to:
  /// **'Search for a book'**
  String get searchBookEmpty;

  /// No description provided for @bookSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reach Open Library. Check your connection or add the book manually.'**
  String get bookSearchFailed;

  /// No description provided for @mediaSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the catalogue. Check your connection or add the title manually.'**
  String get mediaSearchFailed;

  /// No description provided for @gamesSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the catalogue. Check your connection or add the title manually.'**
  String get gamesSearchFailed;

  /// No description provided for @catalogManualEntry.
  ///
  /// In en, this message translates to:
  /// **'Add manually'**
  String get catalogManualEntry;

  /// No description provided for @catalogManualEntryHint.
  ///
  /// In en, this message translates to:
  /// **'Type the title above and tap \"Add manually\". You can fill in the rest later.'**
  String get catalogManualEntryHint;

  /// No description provided for @pinnedNotes.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get pinnedNotes;

  /// No description provided for @metricsTasksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Key views for your tasks'**
  String get metricsTasksSubtitle;

  /// No description provided for @metricsProjectsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Complete overview of your projects'**
  String get metricsProjectsSubtitle;

  /// No description provided for @metricsGoalsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Performance and progress of your goals'**
  String get metricsGoalsSubtitle;

  /// No description provided for @metricsNotesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Quick summary of your notes and notebooks'**
  String get metricsNotesSubtitle;

  /// No description provided for @untitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled'**
  String get untitled;

  /// No description provided for @clearDay.
  ///
  /// In en, this message translates to:
  /// **'Clear day'**
  String get clearDay;

  /// No description provided for @noTasksForDate.
  ///
  /// In en, this message translates to:
  /// **'You have no tasks scheduled for this date.'**
  String get noTasksForDate;

  /// No description provided for @dueThisDay.
  ///
  /// In en, this message translates to:
  /// **'Due this day'**
  String get dueThisDay;

  /// No description provided for @reflection.
  ///
  /// In en, this message translates to:
  /// **'Reflection'**
  String get reflection;

  /// No description provided for @navMedia.
  ///
  /// In en, this message translates to:
  /// **'TV & Movies'**
  String get navMedia;

  /// No description provided for @navGames.
  ///
  /// In en, this message translates to:
  /// **'Games'**
  String get navGames;

  /// No description provided for @navBooks.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get navBooks;

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get helpTitle;

  /// No description provided for @helpQuickCapture.
  ///
  /// In en, this message translates to:
  /// **'Create tasks, notes, projects and more from any screen with the + button.'**
  String get helpQuickCapture;

  /// No description provided for @quickCaptureHint.
  ///
  /// In en, this message translates to:
  /// **'What do you have in mind?'**
  String get quickCaptureHint;

  /// No description provided for @quickCaptureSyntax.
  ///
  /// In en, this message translates to:
  /// **'Write it naturally: “Call the manager tomorrow at 6:30pm #work !high @launch”'**
  String get quickCaptureSyntax;

  /// No description provided for @quickCaptureMenuHint.
  ///
  /// In en, this message translates to:
  /// **'Capture in one line, or choose where it goes.'**
  String get quickCaptureMenuHint;

  /// No description provided for @appearanceThemeLightSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Light background, dark text'**
  String get appearanceThemeLightSubtitle;

  /// No description provided for @appearanceThemeDarkSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Dark background, light text'**
  String get appearanceThemeDarkSubtitle;

  /// No description provided for @appearanceThemeSystemSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Follows your device settings'**
  String get appearanceThemeSystemSubtitle;

  /// No description provided for @appearanceDynamicColor.
  ///
  /// In en, this message translates to:
  /// **'System color'**
  String get appearanceDynamicColor;

  /// No description provided for @appearanceDynamicColorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Builds a Material 3 palette from your accent color'**
  String get appearanceDynamicColorSubtitle;

  /// No description provided for @appearanceAccentNote.
  ///
  /// In en, this message translates to:
  /// **'Accents keep working in both modes'**
  String get appearanceAccentNote;

  /// No description provided for @settingsSectionEffects.
  ///
  /// In en, this message translates to:
  /// **'EFFECTS'**
  String get settingsSectionEffects;

  /// No description provided for @appearanceCornerRadius.
  ///
  /// In en, this message translates to:
  /// **'Corner radius'**
  String get appearanceCornerRadius;

  /// No description provided for @appearanceCornerRadiusSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Roundness of cards, inputs and buttons'**
  String get appearanceCornerRadiusSubtitle;

  /// No description provided for @appearanceAnimationSpeed.
  ///
  /// In en, this message translates to:
  /// **'Animation speed'**
  String get appearanceAnimationSpeed;

  /// No description provided for @appearanceAnimationSpeedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Higher values animate faster'**
  String get appearanceAnimationSpeedSubtitle;

  /// No description provided for @appearanceOledBlack.
  ///
  /// In en, this message translates to:
  /// **'Pure black (OLED)'**
  String get appearanceOledBlack;

  /// No description provided for @appearanceOledBlackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'True black background to save battery'**
  String get appearanceOledBlackSubtitle;

  /// No description provided for @appearanceReduceTransparency.
  ///
  /// In en, this message translates to:
  /// **'Reduce transparency'**
  String get appearanceReduceTransparency;

  /// No description provided for @appearanceReduceTransparencySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Replaces blurred surfaces with solid colors'**
  String get appearanceReduceTransparencySubtitle;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @intentionHint.
  ///
  /// In en, this message translates to:
  /// **'What is the most important thing you want to achieve today?'**
  String get intentionHint;

  /// No description provided for @cancelledTasks.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get cancelledTasks;

  /// No description provided for @startTime.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get startTime;

  /// No description provided for @endTime.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get endTime;

  /// No description provided for @metricsTasksTitle.
  ///
  /// In en, this message translates to:
  /// **'Task metrics'**
  String get metricsTasksTitle;

  /// No description provided for @metricsProjectsTitle.
  ///
  /// In en, this message translates to:
  /// **'Project metrics'**
  String get metricsProjectsTitle;

  /// No description provided for @metricsGoalsTitle.
  ///
  /// In en, this message translates to:
  /// **'Goal metrics'**
  String get metricsGoalsTitle;

  /// No description provided for @metricsNotesTitle.
  ///
  /// In en, this message translates to:
  /// **'Note metrics'**
  String get metricsNotesTitle;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @overallProgress.
  ///
  /// In en, this message translates to:
  /// **'Overall progress'**
  String get overallProgress;

  /// No description provided for @focusTasks.
  ///
  /// In en, this message translates to:
  /// **'Focus tasks'**
  String get focusTasks;

  /// No description provided for @nothingUrgent.
  ///
  /// In en, this message translates to:
  /// **'Nothing urgent'**
  String get nothingUrgent;

  /// No description provided for @noFocusTasksMsg.
  ///
  /// In en, this message translates to:
  /// **'No highlighted tasks to focus on right now.'**
  String get noFocusTasksMsg;

  /// No description provided for @withOverdueTasks.
  ///
  /// In en, this message translates to:
  /// **'With overdue tasks'**
  String get withOverdueTasks;

  /// No description provided for @upcomingDeadlines.
  ///
  /// In en, this message translates to:
  /// **'Upcoming deadlines'**
  String get upcomingDeadlines;

  /// No description provided for @noUpcomingDeadlines.
  ///
  /// In en, this message translates to:
  /// **'No upcoming dates'**
  String get noUpcomingDeadlines;

  /// No description provided for @noUpcomingDeadlinesMsg.
  ///
  /// In en, this message translates to:
  /// **'No projects with an upcoming deadline.'**
  String get noUpcomingDeadlinesMsg;

  /// No description provided for @average.
  ///
  /// In en, this message translates to:
  /// **'Average'**
  String get average;

  /// No description provided for @mostAdvancedGoals.
  ///
  /// In en, this message translates to:
  /// **'Most advanced goals'**
  String get mostAdvancedGoals;

  /// No description provided for @noActiveGoals.
  ///
  /// In en, this message translates to:
  /// **'No active goals'**
  String get noActiveGoals;

  /// No description provided for @noActiveGoalsMsg.
  ///
  /// In en, this message translates to:
  /// **'Create your first goals to see more metrics.'**
  String get noActiveGoalsMsg;

  /// No description provided for @topNotebooks.
  ///
  /// In en, this message translates to:
  /// **'Top notebooks'**
  String get topNotebooks;

  /// No description provided for @noNotebooks.
  ///
  /// In en, this message translates to:
  /// **'No notebooks'**
  String get noNotebooks;

  /// No description provided for @noNotebooksMsg.
  ///
  /// In en, this message translates to:
  /// **'Create notes to start organizing your ideas.'**
  String get noNotebooksMsg;

  /// No description provided for @activeNotebook.
  ///
  /// In en, this message translates to:
  /// **'Active notebook'**
  String get activeNotebook;

  /// No description provided for @booksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your personal library'**
  String get booksSubtitle;

  /// No description provided for @addMediaItem.
  ///
  /// In en, this message translates to:
  /// **'Add movie or series'**
  String get addMediaItem;

  /// No description provided for @addGameItem.
  ///
  /// In en, this message translates to:
  /// **'Add game'**
  String get addGameItem;

  /// No description provided for @addBookItem.
  ///
  /// In en, this message translates to:
  /// **'Add book'**
  String get addBookItem;

  /// No description provided for @labelWithCount.
  ///
  /// In en, this message translates to:
  /// **'{label} ({count})'**
  String labelWithCount(String label, int count);

  /// No description provided for @deleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String deleteConfirmTitle(String name);

  /// No description provided for @resultsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} results'**
  String resultsCount(int count);

  /// No description provided for @changelogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Discover the latest improvements and features added in this update.'**
  String get changelogSubtitle;

  /// No description provided for @changelogGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it!'**
  String get changelogGotIt;

  /// No description provided for @changelogFullNotes.
  ///
  /// In en, this message translates to:
  /// **'View full technical notes'**
  String get changelogFullNotes;

  /// No description provided for @changelogTechnicalTitle.
  ///
  /// In en, this message translates to:
  /// **'Full technical notes'**
  String get changelogTechnicalTitle;

  /// No description provided for @changelogSectionFeatures.
  ///
  /// In en, this message translates to:
  /// **'New features'**
  String get changelogSectionFeatures;

  /// No description provided for @changelogSectionImprovements.
  ///
  /// In en, this message translates to:
  /// **'Improvements and performance'**
  String get changelogSectionImprovements;

  /// No description provided for @changelogSectionSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security and privacy'**
  String get changelogSectionSecurity;

  /// No description provided for @changelogTitle.
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get changelogTitle;

  /// No description provided for @changelogVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String changelogVersion(String version);

  /// No description provided for @appUpdatesSection.
  ///
  /// In en, this message translates to:
  /// **'App news'**
  String get appUpdatesSection;

  /// No description provided for @appUpdatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Important changes'**
  String get appUpdatesTitle;

  /// No description provided for @appUpdatesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show a notice when there are major changes in the app'**
  String get appUpdatesSubtitle;

  /// No description provided for @appUpdateDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'New changes in SGI'**
  String get appUpdateDialogTitle;

  /// No description provided for @appUpdateDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'There are new changes in the app. It is worth taking a look.'**
  String get appUpdateDialogMessage;

  /// No description provided for @appUpdateViewChanges.
  ///
  /// In en, this message translates to:
  /// **'View on GitHub'**
  String get appUpdateViewChanges;

  /// No description provided for @appUpdateDisable.
  ///
  /// In en, this message translates to:
  /// **'Don\'t show again'**
  String get appUpdateDisable;

  /// No description provided for @appUpdateSettingsHint.
  ///
  /// In en, this message translates to:
  /// **'You can turn these notices off in Settings > Notifications.'**
  String get appUpdateSettingsHint;

  /// No description provided for @updatePolicyTitleOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional update available'**
  String get updatePolicyTitleOptional;

  /// No description provided for @updatePolicyTitleRecommended.
  ///
  /// In en, this message translates to:
  /// **'Update recommended'**
  String get updatePolicyTitleRecommended;

  /// No description provided for @updatePolicyTitleMandatory.
  ///
  /// In en, this message translates to:
  /// **'Update required'**
  String get updatePolicyTitleMandatory;

  /// No description provided for @updatePolicyMessageOptional.
  ///
  /// In en, this message translates to:
  /// **'A new version of SGI is available. You can update whenever it suits you.'**
  String get updatePolicyMessageOptional;

  /// No description provided for @updatePolicyMessageRecommended.
  ///
  /// In en, this message translates to:
  /// **'A new version of SGI is available and updating is recommended.'**
  String get updatePolicyMessageRecommended;

  /// No description provided for @updatePolicyMessageMandatory.
  ///
  /// In en, this message translates to:
  /// **'This version of SGI is no longer supported. To keep using the app, download and install the new version. Your local data is preserved.'**
  String get updatePolicyMessageMandatory;

  /// Installed and available versions shown by the update policy gate.
  ///
  /// In en, this message translates to:
  /// **'Installed: {installedVersion} (build {installedBuild}) · Available: {latestVersion} (build {latestBuild})'**
  String updatePolicyVersionLine(
    String installedVersion,
    int installedBuild,
    String latestVersion,
    int latestBuild,
  );

  /// No description provided for @updatePolicyDownload.
  ///
  /// In en, this message translates to:
  /// **'Download update'**
  String get updatePolicyDownload;

  /// No description provided for @updatePolicyLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get updatePolicyLater;

  /// No description provided for @updatePolicyReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get updatePolicyReasonLabel;

  /// No description provided for @updatePolicyShaLabel.
  ///
  /// In en, this message translates to:
  /// **'Verified SHA-256'**
  String get updatePolicyShaLabel;

  /// No description provided for @updatePolicyInstallHint.
  ///
  /// In en, this message translates to:
  /// **'Installation is performed by the official Android installer. SGI never installs APKs silently or deletes your local data.'**
  String get updatePolicyInstallHint;

  /// No description provided for @officialChannelSection.
  ///
  /// In en, this message translates to:
  /// **'Official channel'**
  String get officialChannelSection;

  /// No description provided for @officialChannelTitle.
  ///
  /// In en, this message translates to:
  /// **'Official channel'**
  String get officialChannelTitle;

  /// No description provided for @officialChannelUsingGitHub.
  ///
  /// In en, this message translates to:
  /// **'Using GitHub Gist (legacy)'**
  String get officialChannelUsingGitHub;

  /// No description provided for @officialChannelDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Configure official channel'**
  String get officialChannelDialogTitle;

  /// No description provided for @officialChannelDialogHelp.
  ///
  /// In en, this message translates to:
  /// **'Official channel URL. By default the original SGI repository channel is used (raw.githubusercontent.com/Sergiio12/SGI/HEAD/channel). You can set a self-hosted HTTPS channel or leave it empty for legacy GitHub Gists. Feeds must be signed with the official key.'**
  String get officialChannelDialogHelp;

  /// No description provided for @officialChannelHint.
  ///
  /// In en, this message translates to:
  /// **'https://my-server.example.com/sgi'**
  String get officialChannelHint;

  /// No description provided for @officialChannelUseGitHub.
  ///
  /// In en, this message translates to:
  /// **'Use GitHub Gist (legacy)'**
  String get officialChannelUseGitHub;

  /// No description provided for @officialChannelInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid https:// URL'**
  String get officialChannelInvalid;

  /// No description provided for @requiredUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Update required'**
  String get requiredUpdateTitle;

  /// No description provided for @requiredUpdateCommitMessage.
  ///
  /// In en, this message translates to:
  /// **'A {tag} change was published in the SGI repository ({subject}). You must update the app to continue.'**
  String requiredUpdateCommitMessage(String tag, String subject);

  /// No description provided for @pagesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} pages'**
  String pagesCount(int count);

  /// No description provided for @bookReadingUnknown.
  ///
  /// In en, this message translates to:
  /// **'{current} / ? pages ({percent}%)'**
  String bookReadingUnknown(int current, int percent);

  /// No description provided for @bookPagesProgress.
  ///
  /// In en, this message translates to:
  /// **'{current} / {total} pages'**
  String bookPagesProgress(int current, int total);

  /// No description provided for @bookReadingPages.
  ///
  /// In en, this message translates to:
  /// **'{current} / {total} pages ({percent}%)'**
  String bookReadingPages(int current, int total, int percent);

  /// No description provided for @completedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} completed'**
  String completedCount(int count);

  /// No description provided for @metricsCompletionSummary.
  ///
  /// In en, this message translates to:
  /// **'You completed {percent}% of the tasks registered.'**
  String metricsCompletionSummary(int percent);

  /// No description provided for @previousDay.
  ///
  /// In en, this message translates to:
  /// **'Previous day'**
  String get previousDay;

  /// No description provided for @nextDay.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get nextDay;

  /// No description provided for @agendaForDate.
  ///
  /// In en, this message translates to:
  /// **'Agenda for {date}'**
  String agendaForDate(String date);

  /// No description provided for @totalCount.
  ///
  /// In en, this message translates to:
  /// **'{count} total'**
  String totalCount(int count);

  /// No description provided for @progressOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String progressOfTotal(int done, int total);

  /// No description provided for @deliveryDate.
  ///
  /// In en, this message translates to:
  /// **'Due: {date}'**
  String deliveryDate(String date);

  /// No description provided for @metricsShareOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{count} of {total}'**
  String metricsShareOfTotal(int count, int total);

  /// No description provided for @metricsCompletedPercent.
  ///
  /// In en, this message translates to:
  /// **'Completed: {percent}%'**
  String metricsCompletedPercent(int percent);

  /// No description provided for @metricsCompletedOfTotal.
  ///
  /// In en, this message translates to:
  /// **'Finished: {completed}/{total}'**
  String metricsCompletedOfTotal(int completed, int total);

  /// No description provided for @metricsAverageProgress.
  ///
  /// In en, this message translates to:
  /// **'Average progress: {percent}%'**
  String metricsAverageProgress(int percent);

  /// No description provided for @notebooksCount.
  ///
  /// In en, this message translates to:
  /// **'{count} notebooks'**
  String notebooksCount(int count);

  /// No description provided for @notesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} notes'**
  String notesCount(int count);

  /// No description provided for @eventTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Event type'**
  String get eventTypeLabel;

  /// No description provided for @locationLabel.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get locationLabel;

  /// No description provided for @linkLabel.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get linkLabel;

  /// No description provided for @reminderLabel.
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get reminderLabel;

  /// No description provided for @repetitionLabel.
  ///
  /// In en, this message translates to:
  /// **'Repetition'**
  String get repetitionLabel;

  /// No description provided for @repeatLabel.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeatLabel;

  /// No description provided for @endsLabel.
  ///
  /// In en, this message translates to:
  /// **'Ends'**
  String get endsLabel;

  /// No description provided for @allDay.
  ///
  /// In en, this message translates to:
  /// **'All day'**
  String get allDay;

  /// No description provided for @eventTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Event title'**
  String get eventTitleHint;

  /// No description provided for @eventDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Add a description...'**
  String get eventDescriptionHint;

  /// No description provided for @manageTypes.
  ///
  /// In en, this message translates to:
  /// **'Manage types'**
  String get manageTypes;

  /// No description provided for @dateAndTime.
  ///
  /// In en, this message translates to:
  /// **'Date and time'**
  String get dateAndTime;

  /// No description provided for @searchLocationHint.
  ///
  /// In en, this message translates to:
  /// **'Search location...'**
  String get searchLocationHint;

  /// No description provided for @addLinkHint.
  ///
  /// In en, this message translates to:
  /// **'Add link'**
  String get addLinkHint;

  /// No description provided for @unsavedChangesMessage.
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes. Do you want to discard them?'**
  String get unsavedChangesMessage;

  /// No description provided for @deleteEventTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete event'**
  String get deleteEventTitle;

  /// No description provided for @noReminder.
  ///
  /// In en, this message translates to:
  /// **'No reminder'**
  String get noReminder;

  /// No description provided for @reminderAtTime.
  ///
  /// In en, this message translates to:
  /// **'At time of event'**
  String get reminderAtTime;

  /// No description provided for @reminderOneHour.
  ///
  /// In en, this message translates to:
  /// **'1 hour before'**
  String get reminderOneHour;

  /// No description provided for @reminderOneDay.
  ///
  /// In en, this message translates to:
  /// **'1 day before'**
  String get reminderOneDay;

  /// No description provided for @noRepeat.
  ///
  /// In en, this message translates to:
  /// **'No repeat'**
  String get noRepeat;

  /// No description provided for @everyDay.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get everyDay;

  /// No description provided for @everyWeek.
  ///
  /// In en, this message translates to:
  /// **'Every week'**
  String get everyWeek;

  /// No description provided for @everyMonth.
  ///
  /// In en, this message translates to:
  /// **'Every month'**
  String get everyMonth;

  /// No description provided for @everyYear.
  ///
  /// In en, this message translates to:
  /// **'Every year'**
  String get everyYear;

  /// No description provided for @recurrenceDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get recurrenceDaily;

  /// No description provided for @recurrenceWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get recurrenceWeekly;

  /// No description provided for @recurrenceMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get recurrenceMonthly;

  /// No description provided for @recurrenceYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get recurrenceYearly;

  /// No description provided for @recurrenceDueDateRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a due date to schedule this recurring task and its reminders.'**
  String get recurrenceDueDateRequired;

  /// No description provided for @everyLabel.
  ///
  /// In en, this message translates to:
  /// **'Every'**
  String get everyLabel;

  /// No description provided for @occurrences.
  ///
  /// In en, this message translates to:
  /// **'occurrences'**
  String get occurrences;

  /// No description provided for @neverLabel.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get neverLabel;

  /// No description provided for @afterLabel.
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get afterLabel;

  /// No description provided for @onLabel.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get onLabel;

  /// No description provided for @unitDays.
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get unitDays;

  /// No description provided for @unitWeeks.
  ///
  /// In en, this message translates to:
  /// **'weeks'**
  String get unitWeeks;

  /// No description provided for @unitMonths.
  ///
  /// In en, this message translates to:
  /// **'months'**
  String get unitMonths;

  /// No description provided for @unitYears.
  ///
  /// In en, this message translates to:
  /// **'years'**
  String get unitYears;

  /// No description provided for @reminderMinutesBefore.
  ///
  /// In en, this message translates to:
  /// **'{count} minutes before'**
  String reminderMinutesBefore(int count);

  /// No description provided for @reminderHoursBefore.
  ///
  /// In en, this message translates to:
  /// **'{count} hours before'**
  String reminderHoursBefore(int count);

  /// No description provided for @reminderDaysBefore.
  ///
  /// In en, this message translates to:
  /// **'{count} days before'**
  String reminderDaysBefore(int count);

  /// No description provided for @everyInterval.
  ///
  /// In en, this message translates to:
  /// **'Every {count} {period}'**
  String everyInterval(int count, String period);

  /// No description provided for @timesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} times'**
  String timesCount(int count);

  /// No description provided for @untilDate.
  ///
  /// In en, this message translates to:
  /// **'until {date}'**
  String untilDate(String date);

  /// No description provided for @onWeekday.
  ///
  /// In en, this message translates to:
  /// **'(on {day})'**
  String onWeekday(String day);

  /// No description provided for @onDayOfMonth.
  ///
  /// In en, this message translates to:
  /// **'(on day {day})'**
  String onDayOfMonth(int day);

  /// No description provided for @onMonthDay.
  ///
  /// In en, this message translates to:
  /// **'(on {date})'**
  String onMonthDay(String date);

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// No description provided for @navbarLayoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Navbar layout'**
  String get navbarLayoutTitle;

  /// No description provided for @navbarLabelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Bar labels'**
  String get navbarLabelsTitle;

  /// No description provided for @navbarLabelsAlways.
  ///
  /// In en, this message translates to:
  /// **'Always'**
  String get navbarLabelsAlways;

  /// No description provided for @navbarLabelsSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected only'**
  String get navbarLabelsSelected;

  /// No description provided for @navbarLabelsNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get navbarLabelsNever;

  /// No description provided for @navbarLayoutSaved.
  ///
  /// In en, this message translates to:
  /// **'Navbar layout saved'**
  String get navbarLayoutSaved;

  /// No description provided for @navbarLayoutRestored.
  ///
  /// In en, this message translates to:
  /// **'Navbar layout restored'**
  String get navbarLayoutRestored;

  /// No description provided for @navbarNoItemsMsg.
  ///
  /// In en, this message translates to:
  /// **'No items. Add them from the available ones below.'**
  String get navbarNoItemsMsg;

  /// No description provided for @resetLayout.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetLayout;

  /// No description provided for @showNavbar.
  ///
  /// In en, this message translates to:
  /// **'Show navbar'**
  String get showNavbar;

  /// No description provided for @navbarVisible.
  ///
  /// In en, this message translates to:
  /// **'Bottom bar is visible'**
  String get navbarVisible;

  /// No description provided for @navbarHidden.
  ///
  /// In en, this message translates to:
  /// **'Bottom bar is hidden'**
  String get navbarHidden;

  /// No description provided for @availableLabel.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get availableLabel;

  /// No description provided for @fixedLabel.
  ///
  /// In en, this message translates to:
  /// **'Fixed'**
  String get fixedLabel;

  /// No description provided for @removeLabel.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeLabel;

  /// No description provided for @navbarDragHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder. Minimum {min}, maximum {max} items. Dashboard is always visible.'**
  String navbarDragHint(int min, int max);

  /// No description provided for @navbarMainSection.
  ///
  /// In en, this message translates to:
  /// **'MAIN NAVIGATION ({count} · min {min} / max {max})'**
  String navbarMainSection(int count, int min, int max);

  /// No description provided for @navbarMinimumItems.
  ///
  /// In en, this message translates to:
  /// **'Minimum {count} items'**
  String navbarMinimumItems(int count);

  /// No description provided for @favorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get favorite;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @addToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get addToFavorites;

  /// No description provided for @removeFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get removeFromFavorites;

  /// No description provided for @pin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get pin;

  /// No description provided for @unpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get unpin;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @sharePdf.
  ///
  /// In en, this message translates to:
  /// **'Share PDF'**
  String get sharePdf;

  /// No description provided for @copyContent.
  ///
  /// In en, this message translates to:
  /// **'Copy content'**
  String get copyContent;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @linked.
  ///
  /// In en, this message translates to:
  /// **'Linked'**
  String get linked;

  /// No description provided for @noteDuplicated.
  ///
  /// In en, this message translates to:
  /// **'Note duplicated'**
  String get noteDuplicated;

  /// No description provided for @contentCopiedForSharing.
  ///
  /// In en, this message translates to:
  /// **'Content copied for sharing'**
  String get contentCopiedForSharing;

  /// No description provided for @contentCopiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Content copied to clipboard'**
  String get contentCopiedToClipboard;

  /// No description provided for @noteMovedToNotebook.
  ///
  /// In en, this message translates to:
  /// **'Note moved to \"{name}\"'**
  String noteMovedToNotebook(String name);

  /// No description provided for @taskNotFound.
  ///
  /// In en, this message translates to:
  /// **'Task not found'**
  String get taskNotFound;

  /// No description provided for @notificationErrorTaskFavorite.
  ///
  /// In en, this message translates to:
  /// **'Error changing favorite status'**
  String get notificationErrorTaskFavorite;

  /// No description provided for @notificationErrorTaskSubtask.
  ///
  /// In en, this message translates to:
  /// **'Error changing subtask'**
  String get notificationErrorTaskSubtask;

  /// No description provided for @notificationErrorTaskSubtaskAdd.
  ///
  /// In en, this message translates to:
  /// **'Error adding subtask'**
  String get notificationErrorTaskSubtaskAdd;

  /// No description provided for @notificationErrorTaskBatchDelete.
  ///
  /// In en, this message translates to:
  /// **'Error deleting the selected tasks'**
  String get notificationErrorTaskBatchDelete;

  /// No description provided for @notificationErrorTaskBatchComplete.
  ///
  /// In en, this message translates to:
  /// **'Error completing the selected tasks'**
  String get notificationErrorTaskBatchComplete;

  /// No description provided for @taskCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} (copy)'**
  String taskCopyTitle(String name);

  /// No description provided for @projectCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} (copy)'**
  String projectCopyTitle(String name);

  /// No description provided for @dateLabel.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get dateLabel;

  /// No description provided for @moveLabel.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get moveLabel;

  /// No description provided for @selectionToggle.
  ///
  /// In en, this message translates to:
  /// **'Select item'**
  String get selectionToggle;

  /// No description provided for @selectionSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No items} =1{1 item} other{{count} items}}'**
  String selectionSummary(int count);

  /// No description provided for @selectionHeaderSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No items selected} =1{1 selected} other{{count} selected}}'**
  String selectionHeaderSummary(int count);

  /// No description provided for @exportExcel.
  ///
  /// In en, this message translates to:
  /// **'Export to Excel'**
  String get exportExcel;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @complete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get complete;

  /// No description provided for @notificationErrorNoteCreate.
  ///
  /// In en, this message translates to:
  /// **'Error creating note'**
  String get notificationErrorNoteCreate;

  /// No description provided for @noteNotFound.
  ///
  /// In en, this message translates to:
  /// **'Note not found'**
  String get noteNotFound;

  /// No description provided for @notificationErrorNoteUpdate.
  ///
  /// In en, this message translates to:
  /// **'Error updating note'**
  String get notificationErrorNoteUpdate;

  /// No description provided for @notificationErrorNotePin.
  ///
  /// In en, this message translates to:
  /// **'Error pinning note'**
  String get notificationErrorNotePin;

  /// No description provided for @notificationErrorNoteFavorite.
  ///
  /// In en, this message translates to:
  /// **'Error changing favorite status'**
  String get notificationErrorNoteFavorite;

  /// No description provided for @notificationErrorNoteDelete.
  ///
  /// In en, this message translates to:
  /// **'Error deleting note'**
  String get notificationErrorNoteDelete;

  /// No description provided for @notificationErrorNoteRestore.
  ///
  /// In en, this message translates to:
  /// **'Error restoring note'**
  String get notificationErrorNoteRestore;

  /// No description provided for @notificationErrorNotePermanentDelete.
  ///
  /// In en, this message translates to:
  /// **'Error permanently deleting note'**
  String get notificationErrorNotePermanentDelete;

  /// No description provided for @notificationErrorNotebookRename.
  ///
  /// In en, this message translates to:
  /// **'Error renaming notebook'**
  String get notificationErrorNotebookRename;

  /// No description provided for @notificationErrorNotebookDelete.
  ///
  /// In en, this message translates to:
  /// **'Error deleting notebook'**
  String get notificationErrorNotebookDelete;

  /// No description provided for @noteCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} (copy)'**
  String noteCopyTitle(String name);

  /// No description provided for @noteFormatBold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get noteFormatBold;

  /// No description provided for @noteFormatItalic.
  ///
  /// In en, this message translates to:
  /// **'Italic'**
  String get noteFormatItalic;

  /// No description provided for @noteFormatUnderline.
  ///
  /// In en, this message translates to:
  /// **'Underline'**
  String get noteFormatUnderline;

  /// No description provided for @noteFormatBullet.
  ///
  /// In en, this message translates to:
  /// **'Bulleted list'**
  String get noteFormatBullet;

  /// No description provided for @noteFormatChecklist.
  ///
  /// In en, this message translates to:
  /// **'Checklist'**
  String get noteFormatChecklist;

  /// No description provided for @noteFormatHeading.
  ///
  /// In en, this message translates to:
  /// **'Heading'**
  String get noteFormatHeading;

  /// No description provided for @noteFormatImage.
  ///
  /// In en, this message translates to:
  /// **'Insert image'**
  String get noteFormatImage;

  /// No description provided for @noteTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Note title...'**
  String get noteTitleHint;

  /// No description provided for @noteContentHint.
  ///
  /// In en, this message translates to:
  /// **'Write your note here...'**
  String get noteContentHint;

  /// No description provided for @uploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading...'**
  String get uploading;

  /// No description provided for @noteColor.
  ///
  /// In en, this message translates to:
  /// **'Note color'**
  String get noteColor;

  /// No description provided for @taskColor.
  ///
  /// In en, this message translates to:
  /// **'Agenda color'**
  String get taskColor;

  /// No description provided for @taskCardColorPriority.
  ///
  /// In en, this message translates to:
  /// **'By priority'**
  String get taskCardColorPriority;

  /// No description provided for @taskCardColorCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get taskCardColorCustom;

  /// No description provided for @tagEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Create your first tag'**
  String get tagEmptyHint;

  /// No description provided for @tagEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit tag'**
  String get tagEditTitle;

  /// No description provided for @moveToTrashBody.
  ///
  /// In en, this message translates to:
  /// **'It will be moved to the trash.'**
  String get moveToTrashBody;

  /// No description provided for @allowedFormats.
  ///
  /// In en, this message translates to:
  /// **'Allowed formats: PDF, DOC, DOCX, XLS, XLSX, TXT, images (PNG, JPG, GIF, WEBP), audio, video, ZIP'**
  String get allowedFormats;

  /// No description provided for @notificationErrorFilePick.
  ///
  /// In en, this message translates to:
  /// **'Error selecting files'**
  String get notificationErrorFilePick;

  /// No description provided for @notificationErrorFilePickUnexpected.
  ///
  /// In en, this message translates to:
  /// **'Unexpected error while selecting files'**
  String get notificationErrorFilePickUnexpected;

  /// No description provided for @filesUploadedSummary.
  ///
  /// In en, this message translates to:
  /// **'{uploaded} file(s) uploaded, {failed} failed'**
  String filesUploadedSummary(int uploaded, int failed);

  /// No description provided for @filesUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to upload {count} file(s)'**
  String filesUploadFailed(int count);

  /// No description provided for @filesAttached.
  ///
  /// In en, this message translates to:
  /// **'{count} file(s) attached'**
  String filesAttached(int count);

  /// No description provided for @attachFile.
  ///
  /// In en, this message translates to:
  /// **'Attach file'**
  String get attachFile;

  /// No description provided for @type.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get type;

  /// No description provided for @newLabel.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newLabel;

  /// No description provided for @fromDate.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get fromDate;

  /// No description provided for @toDate.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get toDate;

  /// No description provided for @openFile.
  ///
  /// In en, this message translates to:
  /// **'Open file'**
  String get openFile;

  /// No description provided for @ascending.
  ///
  /// In en, this message translates to:
  /// **'Ascending'**
  String get ascending;

  /// No description provided for @descending.
  ///
  /// In en, this message translates to:
  /// **'Descending'**
  String get descending;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get other;

  /// No description provided for @startAProject.
  ///
  /// In en, this message translates to:
  /// **'Start a project'**
  String get startAProject;

  /// No description provided for @projectsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Organize your work and bring your ideas to life'**
  String get projectsEmptySubtitle;

  /// No description provided for @selectTasks.
  ///
  /// In en, this message translates to:
  /// **'Select tasks'**
  String get selectTasks;

  /// No description provided for @selectNotes.
  ///
  /// In en, this message translates to:
  /// **'Select notes'**
  String get selectNotes;

  /// No description provided for @noGoals.
  ///
  /// In en, this message translates to:
  /// **'No goals'**
  String get noGoals;

  /// No description provided for @defineAGoal.
  ///
  /// In en, this message translates to:
  /// **'Define a goal'**
  String get defineAGoal;

  /// No description provided for @goalsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track your progress toward your goals'**
  String get goalsEmptySubtitle;

  /// No description provided for @goalDuplicated.
  ///
  /// In en, this message translates to:
  /// **'Goal duplicated'**
  String get goalDuplicated;

  /// No description provided for @goalDeleted.
  ///
  /// In en, this message translates to:
  /// **'Goal deleted'**
  String get goalDeleted;

  /// No description provided for @goalsDeleted.
  ///
  /// In en, this message translates to:
  /// **'goal(s) deleted'**
  String get goalsDeleted;

  /// No description provided for @projectDeleted.
  ///
  /// In en, this message translates to:
  /// **'Project deleted'**
  String get projectDeleted;

  /// No description provided for @projectsDeleted.
  ///
  /// In en, this message translates to:
  /// **'project(s) deleted'**
  String get projectsDeleted;

  /// No description provided for @allProjects.
  ///
  /// In en, this message translates to:
  /// **'All projects'**
  String get allProjects;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @adjustFilters.
  ///
  /// In en, this message translates to:
  /// **'Adjust the filters to see more results'**
  String get adjustFilters;

  /// No description provided for @taskDuplicated.
  ///
  /// In en, this message translates to:
  /// **'Task duplicated'**
  String get taskDuplicated;

  /// No description provided for @moveTaskToProject.
  ///
  /// In en, this message translates to:
  /// **'Move task to project'**
  String get moveTaskToProject;

  /// No description provided for @taskMovedToProject.
  ///
  /// In en, this message translates to:
  /// **'Task moved to {name}'**
  String taskMovedToProject(String name);

  /// No description provided for @searchGoalsHint.
  ///
  /// In en, this message translates to:
  /// **'Search goals...'**
  String get searchGoalsHint;

  /// No description provided for @afterOccurrences.
  ///
  /// In en, this message translates to:
  /// **'After N occurrences'**
  String get afterOccurrences;

  /// No description provided for @specificDate.
  ///
  /// In en, this message translates to:
  /// **'Specific date'**
  String get specificDate;

  /// No description provided for @selectDate.
  ///
  /// In en, this message translates to:
  /// **'Select date'**
  String get selectDate;

  /// No description provided for @noSubtasks.
  ///
  /// In en, this message translates to:
  /// **'No subtasks'**
  String get noSubtasks;

  /// No description provided for @inProgressTasks.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get inProgressTasks;

  /// No description provided for @removePin.
  ///
  /// In en, this message translates to:
  /// **'Remove PIN'**
  String get removePin;

  /// No description provided for @pinRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to remove the PIN lock?'**
  String get pinRemoveConfirm;

  /// No description provided for @createPin.
  ///
  /// In en, this message translates to:
  /// **'Create PIN'**
  String get createPin;

  /// No description provided for @enterPin.
  ///
  /// In en, this message translates to:
  /// **'Enter PIN'**
  String get enterPin;

  /// No description provided for @pinHint.
  ///
  /// In en, this message translates to:
  /// **'PIN of 4-6 digits'**
  String get pinHint;

  /// No description provided for @pinMinLength.
  ///
  /// In en, this message translates to:
  /// **'Minimum 4 digits'**
  String get pinMinLength;

  /// No description provided for @pinMaxLength.
  ///
  /// In en, this message translates to:
  /// **'Maximum 6 digits'**
  String get pinMaxLength;

  /// No description provided for @confirmPin.
  ///
  /// In en, this message translates to:
  /// **'Confirm PIN'**
  String get confirmPin;

  /// No description provided for @pinMismatch.
  ///
  /// In en, this message translates to:
  /// **'PINs do not match'**
  String get pinMismatch;

  /// No description provided for @appLockSection.
  ///
  /// In en, this message translates to:
  /// **'APP LOCK'**
  String get appLockSection;

  /// No description provided for @pinLockTitle.
  ///
  /// In en, this message translates to:
  /// **'PIN lock'**
  String get pinLockTitle;

  /// No description provided for @pinConfigured.
  ///
  /// In en, this message translates to:
  /// **'PIN configured'**
  String get pinConfigured;

  /// No description provided for @pinLockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Protect the app with a PIN'**
  String get pinLockSubtitle;

  /// No description provided for @lockTimeoutSection.
  ///
  /// In en, this message translates to:
  /// **'LOCK TIMEOUT'**
  String get lockTimeoutSection;

  /// No description provided for @advancedPrivacySection.
  ///
  /// In en, this message translates to:
  /// **'ADVANCED PRIVACY'**
  String get advancedPrivacySection;

  /// No description provided for @hideInMultitasking.
  ///
  /// In en, this message translates to:
  /// **'Hide content in multitasking'**
  String get hideInMultitasking;

  /// No description provided for @hideInMultitaskingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Hides content in recents and, on Android, blocks screenshots. Useful when sharing your device.'**
  String get hideInMultitaskingSubtitle;

  /// No description provided for @oneMinute.
  ///
  /// In en, this message translates to:
  /// **'1 minute'**
  String get oneMinute;

  /// No description provided for @oneHour.
  ///
  /// In en, this message translates to:
  /// **'1 hour'**
  String get oneHour;

  /// No description provided for @minutesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} minutes'**
  String minutesCount(int count);

  /// No description provided for @notificationsToggleAllSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enable or disable all notifications'**
  String get notificationsToggleAllSubtitle;

  /// No description provided for @notificationsDisabledTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications off'**
  String get notificationsDisabledTitle;

  /// No description provided for @notificationsDisabledBanner.
  ///
  /// In en, this message translates to:
  /// **'Notifications are disabled. You will not receive task reminders.'**
  String get notificationsDisabledBanner;

  /// No description provided for @taskRemindersSection.
  ///
  /// In en, this message translates to:
  /// **'TASK REMINDERS'**
  String get taskRemindersSection;

  /// No description provided for @reminder24hBefore.
  ///
  /// In en, this message translates to:
  /// **'24 hours before'**
  String get reminder24hBefore;

  /// No description provided for @reminder24hSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Receive a notification one day before the due date'**
  String get reminder24hSubtitle;

  /// No description provided for @reminder1hSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Receive a notification one hour before the due date'**
  String get reminder1hSubtitle;

  /// No description provided for @badgeOnAppIcon.
  ///
  /// In en, this message translates to:
  /// **'Badge on app icon'**
  String get badgeOnAppIcon;

  /// No description provided for @badgeOnAppIconSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shows the number of pending notifications on the icon'**
  String get badgeOnAppIconSubtitle;

  /// No description provided for @quietHoursSection.
  ///
  /// In en, this message translates to:
  /// **'QUIET HOURS'**
  String get quietHoursSection;

  /// No description provided for @quietHours.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get quietHours;

  /// No description provided for @quietHoursSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Do not receive notifications during this period'**
  String get quietHoursSubtitle;

  /// No description provided for @preferencesSection.
  ///
  /// In en, this message translates to:
  /// **'PREFERENCES'**
  String get preferencesSection;

  /// No description provided for @overdueTasksTitle.
  ///
  /// In en, this message translates to:
  /// **'Overdue tasks'**
  String get overdueTasksTitle;

  /// No description provided for @overdueTasksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notify when a task becomes overdue'**
  String get overdueTasksSubtitle;

  /// No description provided for @groupNotifications.
  ///
  /// In en, this message translates to:
  /// **'Group notifications'**
  String get groupNotifications;

  /// No description provided for @groupNotificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Groups notifications of the same type'**
  String get groupNotificationsSubtitle;

  /// No description provided for @testNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'Test notification!'**
  String get testNotificationTitle;

  /// No description provided for @testNotificationBody.
  ///
  /// In en, this message translates to:
  /// **'This is a test notification from SGI.'**
  String get testNotificationBody;

  /// No description provided for @testNotificationSent.
  ///
  /// In en, this message translates to:
  /// **'Test notification sent'**
  String get testNotificationSent;

  /// No description provided for @sendTestNotification.
  ///
  /// In en, this message translates to:
  /// **'Send test notification'**
  String get sendTestNotification;

  /// No description provided for @dailySummarySection.
  ///
  /// In en, this message translates to:
  /// **'DAILY SUMMARY'**
  String get dailySummarySection;

  /// No description provided for @dailySummarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Daily notification with the tasks due that day'**
  String get dailySummarySubtitle;

  /// No description provided for @hourLabel.
  ///
  /// In en, this message translates to:
  /// **'Hour'**
  String get hourLabel;

  /// No description provided for @notificationsApplyHint.
  ///
  /// In en, this message translates to:
  /// **'Changes apply immediately and reschedule pending reminders.'**
  String get notificationsApplyHint;

  /// No description provided for @notificationsTimeZoneSection.
  ///
  /// In en, this message translates to:
  /// **'TIME ZONE'**
  String get notificationsTimeZoneSection;

  /// No description provided for @notificationsTimezoneSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reminders, quiet hours and the daily summary use this time zone.'**
  String get notificationsTimezoneSubtitle;

  /// No description provided for @notificationsExactAlarmsTitle.
  ///
  /// In en, this message translates to:
  /// **'Exact reminders'**
  String get notificationsExactAlarmsTitle;

  /// No description provided for @notificationsExactAlarmsChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking exact-alarm access…'**
  String get notificationsExactAlarmsChecking;

  /// No description provided for @notificationsExactAlarmsEnabled.
  ///
  /// In en, this message translates to:
  /// **'Android can deliver reminders at the exact minute.'**
  String get notificationsExactAlarmsEnabled;

  /// No description provided for @notificationsExactAlarmsDisabled.
  ///
  /// In en, this message translates to:
  /// **'Android may delay them. Tap to allow exact alarms.'**
  String get notificationsExactAlarmsDisabled;

  /// No description provided for @timezoneUseDevice.
  ///
  /// In en, this message translates to:
  /// **'Use device time zone'**
  String get timezoneUseDevice;

  /// No description provided for @timezoneAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get timezoneAutomatic;

  /// No description provided for @timezoneSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search city or region'**
  String get timezoneSearchHint;

  /// No description provided for @timezoneNoResults.
  ///
  /// In en, this message translates to:
  /// **'No time zones found'**
  String get timezoneNoResults;

  /// No description provided for @defaultReminder.
  ///
  /// In en, this message translates to:
  /// **'Default reminder'**
  String get defaultReminder;

  /// No description provided for @defaultReminderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Time before the due date for new tasks'**
  String get defaultReminderSubtitle;

  /// No description provided for @muteBetween.
  ///
  /// In en, this message translates to:
  /// **'Mute notifications between'**
  String get muteBetween;

  /// No description provided for @selectTimezone.
  ///
  /// In en, this message translates to:
  /// **'Select time zone'**
  String get selectTimezone;

  /// No description provided for @oneDay.
  ///
  /// In en, this message translates to:
  /// **'1 day'**
  String get oneDay;

  /// No description provided for @hoursCount.
  ///
  /// In en, this message translates to:
  /// **'{count} hours'**
  String hoursCount(int count);

  /// No description provided for @preferencesCalendarSection.
  ///
  /// In en, this message translates to:
  /// **'CALENDAR'**
  String get preferencesCalendarSection;

  /// No description provided for @preferencesCountry.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get preferencesCountry;

  /// No description provided for @preferencesCountrySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Used to show holidays in the calendar'**
  String get preferencesCountrySubtitle;

  /// No description provided for @preferencesShowHolidays.
  ///
  /// In en, this message translates to:
  /// **'Show holidays'**
  String get preferencesShowHolidays;

  /// No description provided for @preferencesShowHolidaysSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shows national holidays and those of the selected region'**
  String get preferencesShowHolidaysSubtitle;

  /// No description provided for @holidayRegion.
  ///
  /// In en, this message translates to:
  /// **'Holiday region'**
  String get holidayRegion;

  /// No description provided for @holidayRegionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose your autonomous community to include its regional holidays. Without a region, only national holidays are shown.'**
  String get holidayRegionSubtitle;

  /// No description provided for @holidayRegionAllCountry.
  ///
  /// In en, this message translates to:
  /// **'All country (national only)'**
  String get holidayRegionAllCountry;

  /// No description provided for @preferencesNavigationSection.
  ///
  /// In en, this message translates to:
  /// **'NAVIGATION'**
  String get preferencesNavigationSection;

  /// No description provided for @preferencesNavbarLayout.
  ///
  /// In en, this message translates to:
  /// **'Navbar layout'**
  String get preferencesNavbarLayout;

  /// No description provided for @preferencesNavbarHidden.
  ///
  /// In en, this message translates to:
  /// **'Navbar hidden · Tap to configure'**
  String get preferencesNavbarHidden;

  /// No description provided for @preferencesStartScreen.
  ///
  /// In en, this message translates to:
  /// **'Start screen'**
  String get preferencesStartScreen;

  /// No description provided for @preferencesStartScreenHint.
  ///
  /// In en, this message translates to:
  /// **'Tab shown when the app opens'**
  String get preferencesStartScreenHint;

  /// No description provided for @preferencesSidebarVisibility.
  ///
  /// In en, this message translates to:
  /// **'Tabs in the sidebar'**
  String get preferencesSidebarVisibility;

  /// No description provided for @preferencesSidebarVisibilityHint.
  ///
  /// In en, this message translates to:
  /// **'Hide the ones you do not want to see'**
  String get preferencesSidebarVisibilityHint;

  /// No description provided for @holidayColor.
  ///
  /// In en, this message translates to:
  /// **'Holiday color'**
  String get holidayColor;

  /// No description provided for @countrySpain.
  ///
  /// In en, this message translates to:
  /// **'Spain'**
  String get countrySpain;

  /// No description provided for @countryMexico.
  ///
  /// In en, this message translates to:
  /// **'Mexico'**
  String get countryMexico;

  /// No description provided for @countryArgentina.
  ///
  /// In en, this message translates to:
  /// **'Argentina'**
  String get countryArgentina;

  /// No description provided for @countryColombia.
  ///
  /// In en, this message translates to:
  /// **'Colombia'**
  String get countryColombia;

  /// No description provided for @countryChile.
  ///
  /// In en, this message translates to:
  /// **'Chile'**
  String get countryChile;

  /// No description provided for @countryPeru.
  ///
  /// In en, this message translates to:
  /// **'Peru'**
  String get countryPeru;

  /// No description provided for @countryUnitedStates.
  ///
  /// In en, this message translates to:
  /// **'United States'**
  String get countryUnitedStates;

  /// No description provided for @countryUnitedKingdom.
  ///
  /// In en, this message translates to:
  /// **'United Kingdom'**
  String get countryUnitedKingdom;

  /// No description provided for @countryFrance.
  ///
  /// In en, this message translates to:
  /// **'France'**
  String get countryFrance;

  /// No description provided for @countryGermany.
  ///
  /// In en, this message translates to:
  /// **'Germany'**
  String get countryGermany;

  /// No description provided for @countryItaly.
  ///
  /// In en, this message translates to:
  /// **'Italy'**
  String get countryItaly;

  /// No description provided for @countryPortugal.
  ///
  /// In en, this message translates to:
  /// **'Portugal'**
  String get countryPortugal;

  /// No description provided for @countryBrazil.
  ///
  /// In en, this message translates to:
  /// **'Brazil'**
  String get countryBrazil;

  /// No description provided for @preferencesNavbarItemsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} items · Tap to customize'**
  String preferencesNavbarItemsCount(int count);

  /// No description provided for @informationSection.
  ///
  /// In en, this message translates to:
  /// **'INFORMATION'**
  String get informationSection;

  /// No description provided for @nameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get nameLabel;

  /// No description provided for @aboutAuthor.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get aboutAuthor;

  /// No description provided for @aboutBuild.
  ///
  /// In en, this message translates to:
  /// **'Build'**
  String get aboutBuild;

  /// No description provided for @aboutPackage.
  ///
  /// In en, this message translates to:
  /// **'Package'**
  String get aboutPackage;

  /// No description provided for @aboutPlatform.
  ///
  /// In en, this message translates to:
  /// **'Platform'**
  String get aboutPlatform;

  /// No description provided for @aboutCopyDetails.
  ///
  /// In en, this message translates to:
  /// **'Copy version and diagnostic details'**
  String get aboutCopyDetails;

  /// No description provided for @aboutCopyDetailsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Version, build, platform, commit and fingerprint'**
  String get aboutCopyDetailsSubtitle;

  /// No description provided for @aboutLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link'**
  String get aboutLinkFailed;

  /// No description provided for @copyLabel.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyLabel;

  /// No description provided for @aboutLicenseName.
  ///
  /// In en, this message translates to:
  /// **'PolyForm Noncommercial License 1.0.0'**
  String get aboutLicenseName;

  /// No description provided for @aboutViewLicense.
  ///
  /// In en, this message translates to:
  /// **'View full license'**
  String get aboutViewLicense;

  /// No description provided for @aboutViewSource.
  ///
  /// In en, this message translates to:
  /// **'View source code'**
  String get aboutViewSource;

  /// No description provided for @aboutProjectSection.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get aboutProjectSection;

  /// No description provided for @legalSection.
  ///
  /// In en, this message translates to:
  /// **'Legal'**
  String get legalSection;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicy;

  /// No description provided for @privacyPolicySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Version 2.2 · 24 December 2026'**
  String get privacyPolicySubtitle;

  /// No description provided for @legalNotice.
  ///
  /// In en, this message translates to:
  /// **'Legal notice'**
  String get legalNotice;

  /// No description provided for @legalNoticeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Version 2.2 · 24 December 2026'**
  String get legalNoticeSubtitle;

  /// No description provided for @termsOfUse.
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get termsOfUse;

  /// No description provided for @termsOfUseSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Official binary terms · Version 2.2'**
  String get termsOfUseSubtitle;

  /// No description provided for @legalDocumentLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'The document could not be loaded.'**
  String get legalDocumentLoadFailed;

  /// No description provided for @legalSourceNote.
  ///
  /// In en, this message translates to:
  /// **'Document bundled in the app from the official repository.'**
  String get legalSourceNote;

  /// No description provided for @legalViewInRepository.
  ///
  /// In en, this message translates to:
  /// **'View in repository'**
  String get legalViewInRepository;

  /// No description provided for @acknowledgementsSection.
  ///
  /// In en, this message translates to:
  /// **'ACKNOWLEDGEMENTS'**
  String get acknowledgementsSection;

  /// No description provided for @openSourceLicenses.
  ///
  /// In en, this message translates to:
  /// **'Third-party licenses'**
  String get openSourceLicenses;

  /// No description provided for @openSourceLicensesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Third-party packages and fonts'**
  String get openSourceLicensesSubtitle;

  /// No description provided for @contactDeveloper.
  ///
  /// In en, this message translates to:
  /// **'Contact the developer'**
  String get contactDeveloper;

  /// No description provided for @contactDeveloperSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tapping here will open your email app to contact the developer.'**
  String get contactDeveloperSubtitle;

  /// No description provided for @aboutTechnicalDetails.
  ///
  /// In en, this message translates to:
  /// **'Technical details'**
  String get aboutTechnicalDetails;

  /// No description provided for @aboutEmailSubject.
  ///
  /// In en, this message translates to:
  /// **'SGI support · {version}'**
  String aboutEmailSubject(String version);

  /// No description provided for @aboutEmailGreeting.
  ///
  /// In en, this message translates to:
  /// **'Hello,'**
  String get aboutEmailGreeting;

  /// No description provided for @aboutEmailIntro.
  ///
  /// In en, this message translates to:
  /// **'I am using SGI {version}. I would like to comment on the following:'**
  String aboutEmailIntro(String version);

  /// No description provided for @aboutEmailPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Describe the problem or suggestion here. If it is a bug, say what you were doing, what you expected to happen and what happened instead.'**
  String get aboutEmailPlaceholder;

  /// No description provided for @aboutEmailDiagnosticsTitle.
  ///
  /// In en, this message translates to:
  /// **'Technical details'**
  String get aboutEmailDiagnosticsTitle;

  /// No description provided for @aboutEmailDiagnosticsNote.
  ///
  /// In en, this message translates to:
  /// **'These are included automatically so the problem can be reproduced; you do not need to edit them.'**
  String get aboutEmailDiagnosticsNote;

  /// No description provided for @permissionsTitle.
  ///
  /// In en, this message translates to:
  /// **'SGI permissions'**
  String get permissionsTitle;

  /// No description provided for @permissionsEyebrow.
  ///
  /// In en, this message translates to:
  /// **'QUICK SETUP'**
  String get permissionsEyebrow;

  /// No description provided for @permissionsHeroTitle.
  ///
  /// In en, this message translates to:
  /// **'Get SGI fully ready'**
  String get permissionsHeroTitle;

  /// No description provided for @permissionsHeroBody.
  ///
  /// In en, this message translates to:
  /// **'We only ask for the permissions used by the app\'s features. You can change them at any time in the system settings.'**
  String get permissionsHeroBody;

  /// No description provided for @permissionsProgress.
  ///
  /// In en, this message translates to:
  /// **'{granted} of {total} active'**
  String permissionsProgress(int granted, int total);

  /// No description provided for @permissionsReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'All set'**
  String get permissionsReadyTitle;

  /// No description provided for @permissionsReadyBody.
  ///
  /// In en, this message translates to:
  /// **'SGI has everything it needs to work normally.'**
  String get permissionsReadyBody;

  /// No description provided for @permissionsWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Check permissions'**
  String get permissionsWarningTitle;

  /// No description provided for @permissionsWarningBody.
  ///
  /// In en, this message translates to:
  /// **'If you do not accept these permissions, some features such as on-time reminders or maps may be unavailable. You can enable them later in Settings > Permissions.'**
  String get permissionsWarningBody;

  /// No description provided for @permissionsNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get permissionsNotificationsTitle;

  /// No description provided for @permissionsNotificationsBody.
  ///
  /// In en, this message translates to:
  /// **'Task and event reminders, the daily summary and due-date alerts.'**
  String get permissionsNotificationsBody;

  /// No description provided for @permissionsExactAlarmsTitle.
  ///
  /// In en, this message translates to:
  /// **'Exact alarms'**
  String get permissionsExactAlarmsTitle;

  /// No description provided for @permissionsExactAlarmsBody.
  ///
  /// In en, this message translates to:
  /// **'On Android 12 or newer, they let alerts arrive at the exact time even when the phone is idle.'**
  String get permissionsExactAlarmsBody;

  /// No description provided for @permissionsLocationTitle.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get permissionsLocationTitle;

  /// No description provided for @permissionsLocationBody.
  ///
  /// In en, this message translates to:
  /// **'Save where you parked and show nearby places on the map.'**
  String get permissionsLocationBody;

  /// No description provided for @permissionsGranted.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get permissionsGranted;

  /// No description provided for @permissionsPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get permissionsPending;

  /// No description provided for @permissionsAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get permissionsAllow;

  /// No description provided for @permissionsRequestAll.
  ///
  /// In en, this message translates to:
  /// **'Enable permissions'**
  String get permissionsRequestAll;

  /// No description provided for @permissionsContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get permissionsContinue;

  /// No description provided for @permissionsLater.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get permissionsLater;

  /// No description provided for @permissionsError.
  ///
  /// In en, this message translates to:
  /// **'Could not open this permission. Try again from the system settings.'**
  String get permissionsError;

  /// No description provided for @permissionsWhyTitle.
  ///
  /// In en, this message translates to:
  /// **'Why these permissions?'**
  String get permissionsWhyTitle;

  /// No description provided for @permissionsWhyBody.
  ///
  /// In en, this message translates to:
  /// **'SGI runs on your device and does not send your data to the developer. Each permission is only used for the feature explained here.'**
  String get permissionsWhyBody;

  /// No description provided for @permissionsBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Permissions needed'**
  String get permissionsBannerTitle;

  /// No description provided for @permissionsBannerBody.
  ///
  /// In en, this message translates to:
  /// **'SGI may not work normally. Enable them so everything works.'**
  String get permissionsBannerBody;

  /// No description provided for @permissionsBannerAction.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get permissionsBannerAction;

  /// No description provided for @permissionsSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications, exact alarms and location'**
  String get permissionsSettingsSubtitle;

  /// No description provided for @helpChapterStart.
  ///
  /// In en, this message translates to:
  /// **'START HERE'**
  String get helpChapterStart;

  /// No description provided for @helpChapterOrganize.
  ///
  /// In en, this message translates to:
  /// **'ORGANIZE YOUR WORK'**
  String get helpChapterOrganize;

  /// No description provided for @helpChapterPlan.
  ///
  /// In en, this message translates to:
  /// **'PLAN AND REVIEW'**
  String get helpChapterPlan;

  /// No description provided for @helpChapterMoney.
  ///
  /// In en, this message translates to:
  /// **'MONEY'**
  String get helpChapterMoney;

  /// No description provided for @helpChapterCollections.
  ///
  /// In en, this message translates to:
  /// **'COLLECTIONS'**
  String get helpChapterCollections;

  /// No description provided for @helpChapterHealth.
  ///
  /// In en, this message translates to:
  /// **'HEALTH AND WELLBEING'**
  String get helpChapterHealth;

  /// No description provided for @helpChapterSettings.
  ///
  /// In en, this message translates to:
  /// **'SETTINGS AND PRIVACY'**
  String get helpChapterSettings;

  /// No description provided for @helpDashboardDesc.
  ///
  /// In en, this message translates to:
  /// **'Your day at a glance: intention, weekly review, progress, module summaries, agenda and next actions.'**
  String get helpDashboardDesc;

  /// No description provided for @helpTasksDesc.
  ///
  /// In en, this message translates to:
  /// **'Priorities, due dates, reminders, subtasks and list, board and agenda views. Tap + to capture a task in one line.'**
  String get helpTasksDesc;

  /// No description provided for @helpCalendarDesc.
  ///
  /// In en, this message translates to:
  /// **'Month, week, day and agenda views with events, tasks and project deadlines; optional public holidays for your region.'**
  String get helpCalendarDesc;

  /// No description provided for @helpProjectsDesc.
  ///
  /// In en, this message translates to:
  /// **'Group tasks into projects, follow their progress and start from built-in templates.'**
  String get helpProjectsDesc;

  /// No description provided for @helpGoalsDesc.
  ///
  /// In en, this message translates to:
  /// **'Measurable monthly, quarterly or yearly goals, linked to your projects.'**
  String get helpGoalsDesc;

  /// No description provided for @helpNotesDesc.
  ///
  /// In en, this message translates to:
  /// **'Rich notes with notebooks, tags, attachments and links to tasks, projects and goals.'**
  String get helpNotesDesc;

  /// No description provided for @helpDiaryDesc.
  ///
  /// In en, this message translates to:
  /// **'A daily entry with mood, rating and templates; export it to PDF, Markdown or JSON.'**
  String get helpDiaryDesc;

  /// No description provided for @helpFinanceDesc.
  ///
  /// In en, this message translates to:
  /// **'Income, expenses, budgets and per-category limits; import CSV/XLSX and export a month to XLSX or PDF.'**
  String get helpFinanceDesc;

  /// No description provided for @helpTripsDesc.
  ///
  /// In en, this message translates to:
  /// **'Trips and destinations, with cover photos and memories.'**
  String get helpTripsDesc;

  /// No description provided for @helpParkingDesc.
  ///
  /// In en, this message translates to:
  /// **'Save where you parked with an optional encrypted photo and review recent spots.'**
  String get helpParkingDesc;

  /// No description provided for @helpMediaDesc.
  ///
  /// In en, this message translates to:
  /// **'Your TV and movie library, with catalogue search and status tracking.'**
  String get helpMediaDesc;

  /// No description provided for @helpGamesDesc.
  ///
  /// In en, this message translates to:
  /// **'Your video-game library with status, personal rating, platform tags and catalogue search.'**
  String get helpGamesDesc;

  /// No description provided for @helpBooksDesc.
  ///
  /// In en, this message translates to:
  /// **'Your reading library, with catalogue search, reading progress and states.'**
  String get helpBooksDesc;

  /// No description provided for @helpMedicationsDesc.
  ///
  /// In en, this message translates to:
  /// **'Daily intakes and treatment plans with several times a day; pause a plan without losing its history.'**
  String get helpMedicationsDesc;

  /// No description provided for @helpGymDesc.
  ///
  /// In en, this message translates to:
  /// **'Workouts with exercises, weight records and progress views; copy the last session or reuse recent exercises.'**
  String get helpGymDesc;

  /// No description provided for @helpSettingsDesc.
  ///
  /// In en, this message translates to:
  /// **'Appearance, navigation, notifications, permissions, privacy, backups, data sources and offline legal documents.'**
  String get helpSettingsDesc;

  /// No description provided for @helpTourStepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String helpTourStepOf(int current, int total);

  /// No description provided for @helpTourSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip tour'**
  String get helpTourSkip;

  /// No description provided for @helpTourFinish.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get helpTourFinish;

  /// No description provided for @helpTourNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get helpTourNext;

  /// No description provided for @helpCenterTitle.
  ///
  /// In en, this message translates to:
  /// **'Help center'**
  String get helpCenterTitle;

  /// No description provided for @helpCenterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Guides and answers to make SGI work the way you do.'**
  String get helpCenterSubtitle;

  /// No description provided for @helpSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search help answers'**
  String get helpSearchHint;

  /// No description provided for @helpSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No results for “{query}”. Try another word or clear the search.'**
  String helpSearchEmpty(String query);

  /// No description provided for @helpSearchOnly.
  ///
  /// In en, this message translates to:
  /// **'Help section only'**
  String get helpSearchOnly;

  /// No description provided for @helpSearchSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Popular searches'**
  String get helpSearchSuggestions;

  /// No description provided for @helpSearchSuggestionReminders.
  ///
  /// In en, this message translates to:
  /// **'reminders'**
  String get helpSearchSuggestionReminders;

  /// No description provided for @helpSearchSuggestionBackup.
  ///
  /// In en, this message translates to:
  /// **'backup'**
  String get helpSearchSuggestionBackup;

  /// No description provided for @helpSearchSuggestionLock.
  ///
  /// In en, this message translates to:
  /// **'lock'**
  String get helpSearchSuggestionLock;

  /// No description provided for @helpSearchSuggestionPermissions.
  ///
  /// In en, this message translates to:
  /// **'permissions'**
  String get helpSearchSuggestionPermissions;

  /// No description provided for @helpSearchSuggestionOffline.
  ///
  /// In en, this message translates to:
  /// **'offline'**
  String get helpSearchSuggestionOffline;

  /// No description provided for @helpSearchSuggestionSync.
  ///
  /// In en, this message translates to:
  /// **'sync'**
  String get helpSearchSuggestionSync;

  /// No description provided for @helpSearchResults.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No results in help} =1{1 result in help} other{{count} results in help}}'**
  String helpSearchResults(int count);

  /// No description provided for @helpQuickStartTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick start'**
  String get helpQuickStartTitle;

  /// No description provided for @helpQuickStartSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Three steps to go from an empty app to a working system.'**
  String get helpQuickStartSubtitle;

  /// No description provided for @helpQuickStart1Title.
  ///
  /// In en, this message translates to:
  /// **'Capture in seconds'**
  String get helpQuickStart1Title;

  /// No description provided for @helpQuickStart2Title.
  ///
  /// In en, this message translates to:
  /// **'Give everything a place'**
  String get helpQuickStart2Title;

  /// No description provided for @helpQuickStart2Body.
  ///
  /// In en, this message translates to:
  /// **'Group tasks into projects, link notes and goals, and review your objectives every week.'**
  String get helpQuickStart2Body;

  /// No description provided for @helpQuickStart3Title.
  ///
  /// In en, this message translates to:
  /// **'Review and adjust'**
  String get helpQuickStart3Title;

  /// No description provided for @helpQuickStart3Body.
  ///
  /// In en, this message translates to:
  /// **'Check the dashboard, close your week with the weekly review and tune your reminders.'**
  String get helpQuickStart3Body;

  /// No description provided for @helpFaqTitle.
  ///
  /// In en, this message translates to:
  /// **'Frequently asked questions'**
  String get helpFaqTitle;

  /// No description provided for @helpFaqSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Short answers to the things people ask most.'**
  String get helpFaqSubtitle;

  /// No description provided for @helpFaqNotificationsQ.
  ///
  /// In en, this message translates to:
  /// **'Why did a notification arrive late?'**
  String get helpFaqNotificationsQ;

  /// No description provided for @helpFaqNotificationsA.
  ///
  /// In en, this message translates to:
  /// **'Android only guarantees the exact time when SGI has the exact-alarm permission. Enable it in Settings > Notifications. After you grant it, SGI reschedules pending reminders.'**
  String get helpFaqNotificationsA;

  /// No description provided for @helpFaqPermissionsQ.
  ///
  /// In en, this message translates to:
  /// **'What permissions does SGI need and why?'**
  String get helpFaqPermissionsQ;

  /// No description provided for @helpFaqPermissionsA.
  ///
  /// In en, this message translates to:
  /// **'Only notifications, exact alarms and location. Review and enable them in Settings > SGI permissions; if any is missing, a warning stays at the top of the home screen.'**
  String get helpFaqPermissionsA;

  /// No description provided for @helpFaqDataQ.
  ///
  /// In en, this message translates to:
  /// **'Where is my data stored?'**
  String get helpFaqDataQ;

  /// No description provided for @helpFaqDataA.
  ///
  /// In en, this message translates to:
  /// **'On this device, encrypted with AES-256-GCM. SGI has no account or server of its own; nothing is uploaded to the author. Optional lookups contact third-party services only when you use them.'**
  String get helpFaqDataA;

  /// No description provided for @helpFaqBackupQ.
  ///
  /// In en, this message translates to:
  /// **'How do I make a backup?'**
  String get helpFaqBackupQ;

  /// No description provided for @helpFaqBackupA.
  ///
  /// In en, this message translates to:
  /// **'Go to Settings > Data > Data management and tap Export backup (passphrase of at least 12 characters). Keep the passphrase safe: without it the backup cannot be restored, not even by the developer.'**
  String get helpFaqBackupA;

  /// No description provided for @helpFaqOfflineQ.
  ///
  /// In en, this message translates to:
  /// **'Does it work offline?'**
  String get helpFaqOfflineQ;

  /// No description provided for @helpFaqOfflineA.
  ///
  /// In en, this message translates to:
  /// **'Yes. Records, global search, reminders, settings, backups and the bundled legal documents work without a connection. Optional lookups such as catalogue search, maps, holidays and destination images need the internet.'**
  String get helpFaqOfflineA;

  /// No description provided for @helpFaqLicenseQ.
  ///
  /// In en, this message translates to:
  /// **'What license does SGI use?'**
  String get helpFaqLicenseQ;

  /// No description provided for @helpFaqLicenseA.
  ///
  /// In en, this message translates to:
  /// **'The standard PolyForm Noncommercial License 1.0.0. It allows noncommercial use, personal study, changes and distribution for noncommercial purposes, provided the license and Required Notice are kept. Commercial use is not permitted. Read the full text in Settings > About > License.'**
  String get helpFaqLicenseA;

  /// No description provided for @helpFaqLockQ.
  ///
  /// In en, this message translates to:
  /// **'How do I protect the app?'**
  String get helpFaqLockQ;

  /// No description provided for @helpFaqLockA.
  ///
  /// In en, this message translates to:
  /// **'In Settings > Privacy & Security enable the lock with PIN or biometrics and hide the app in the task switcher.'**
  String get helpFaqLockA;

  /// No description provided for @helpFaqSyncQ.
  ///
  /// In en, this message translates to:
  /// **'Does SGI sync between devices or need an account?'**
  String get helpFaqSyncQ;

  /// No description provided for @helpFaqSyncA.
  ///
  /// In en, this message translates to:
  /// **'No. There is no account, cloud or cross-device sync. To move your data, export a passphrase-encrypted portable backup in Settings > Data management and restore it on the other device. Internal backups stay on this installation.'**
  String get helpFaqSyncA;

  /// No description provided for @helpFaqWidgetsQ.
  ///
  /// In en, this message translates to:
  /// **'Are there home-screen widgets or system calendar sync?'**
  String get helpFaqWidgetsQ;

  /// No description provided for @helpFaqWidgetsA.
  ///
  /// In en, this message translates to:
  /// **'Not yet. The Widgets page in Settings is a preview and native widgets are not available. The calendar is internal: SGI does not read or write your system calendar.'**
  String get helpFaqWidgetsA;

  /// No description provided for @helpFaqLegalQ.
  ///
  /// In en, this message translates to:
  /// **'Where can I read the privacy policy and legal terms?'**
  String get helpFaqLegalQ;

  /// No description provided for @helpFaqLegalA.
  ///
  /// In en, this message translates to:
  /// **'Open Settings > About to read the Privacy Policy, Legal Notice and Terms of Use bundled with the app; you can read them offline. The license viewer also lists third-party and font licenses.'**
  String get helpFaqLegalA;

  /// No description provided for @helpTourCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Guided tour'**
  String get helpTourCardTitle;

  /// No description provided for @helpTourCardBody.
  ///
  /// In en, this message translates to:
  /// **'Walk through all fifteen modules and Settings with real screenshots and a short explanation.'**
  String get helpTourCardBody;

  /// No description provided for @helpTourStart.
  ///
  /// In en, this message translates to:
  /// **'Start tour'**
  String get helpTourStart;

  /// No description provided for @helpNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications on time'**
  String get helpNotificationsTitle;

  /// No description provided for @helpNotificationsBody.
  ///
  /// In en, this message translates to:
  /// **'Android may delay alerts if the exact-alarm permission is missing. Turn it on in notification settings; SGI reschedules pending reminders as soon as it is granted.'**
  String get helpNotificationsBody;

  /// No description provided for @helpNotificationsOpen.
  ///
  /// In en, this message translates to:
  /// **'Open notification settings'**
  String get helpNotificationsOpen;

  /// No description provided for @notificationContent.
  ///
  /// In en, this message translates to:
  /// **'Notification content'**
  String get notificationContent;

  /// No description provided for @notificationContentSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Customize notification icons and texts'**
  String get notificationContentSubtitle;

  /// No description provided for @settingsMailLaunchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open a mail app. Write to {email}'**
  String settingsMailLaunchFailed(String email);

  /// No description provided for @widgetsTodaySection.
  ///
  /// In en, this message translates to:
  /// **'TODAY WIDGET'**
  String get widgetsTodaySection;

  /// No description provided for @todayTasksWidget.
  ///
  /// In en, this message translates to:
  /// **'Today\'s tasks widget'**
  String get todayTasksWidget;

  /// No description provided for @todayTasksWidgetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shows your task summary on the home screen'**
  String get todayTasksWidgetSubtitle;

  /// No description provided for @widgetsPreviewNotice.
  ///
  /// In en, this message translates to:
  /// **'Home screen widgets are not available yet. This screen is a preview of the planned widget; there is nothing to install.'**
  String get widgetsPreviewNotice;

  /// No description provided for @notificationCustomReminderSection.
  ///
  /// In en, this message translates to:
  /// **'CUSTOM REMINDER'**
  String get notificationCustomReminderSection;

  /// No description provided for @notification24hSection.
  ///
  /// In en, this message translates to:
  /// **'24 HOURS BEFORE'**
  String get notification24hSection;

  /// No description provided for @notification1hSection.
  ///
  /// In en, this message translates to:
  /// **'1 HOUR BEFORE'**
  String get notification1hSection;

  /// No description provided for @notificationRecurringSection.
  ///
  /// In en, this message translates to:
  /// **'RECURRING TASKS'**
  String get notificationRecurringSection;

  /// No description provided for @notificationTaskOverdueSection.
  ///
  /// In en, this message translates to:
  /// **'TASK OVERDUE'**
  String get notificationTaskOverdueSection;

  /// No description provided for @notificationEventsSection.
  ///
  /// In en, this message translates to:
  /// **'EVENTS'**
  String get notificationEventsSection;

  /// No description provided for @notificationContentSaved.
  ///
  /// In en, this message translates to:
  /// **'Notification content saved'**
  String get notificationContentSaved;

  /// No description provided for @defaultsRestored.
  ///
  /// In en, this message translates to:
  /// **'Default values restored'**
  String get defaultsRestored;

  /// No description provided for @restoreDefaultsTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore default notifications?'**
  String get restoreDefaultsTitle;

  /// No description provided for @restoreDefaultsConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Your custom notification texts will be replaced by the default ones. This cannot be undone.'**
  String get restoreDefaultsConfirmation;

  /// No description provided for @titleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get titleLabel;

  /// No description provided for @bodyLabel.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get bodyLabel;

  /// No description provided for @bodyWithTasks.
  ///
  /// In en, this message translates to:
  /// **'Text (with tasks)'**
  String get bodyWithTasks;

  /// No description provided for @bodyWithoutTasks.
  ///
  /// In en, this message translates to:
  /// **'Text (without tasks)'**
  String get bodyWithoutTasks;

  /// No description provided for @restoreDefaults.
  ///
  /// In en, this message translates to:
  /// **'Restore default values'**
  String get restoreDefaults;

  /// No description provided for @percentCompleted.
  ///
  /// In en, this message translates to:
  /// **'{percent}% completed'**
  String percentCompleted(int percent);

  /// No description provided for @calculating.
  ///
  /// In en, this message translates to:
  /// **'Calculating…'**
  String get calculating;

  /// No description provided for @storageDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get storageDocuments;

  /// No description provided for @storageMetadata.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get storageMetadata;

  /// No description provided for @storageBackups.
  ///
  /// In en, this message translates to:
  /// **'Backups'**
  String get storageBackups;

  /// No description provided for @storageTemporary.
  ///
  /// In en, this message translates to:
  /// **'Temporary'**
  String get storageTemporary;

  /// No description provided for @storageFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get storageFiles;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @exportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Creates a passphrase-encrypted copy you can keep off-device or move to another device.'**
  String get exportSubtitle;

  /// No description provided for @importSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Restores an automatic backup from this device or an encrypted file exported earlier. It replaces the current data.'**
  String get importSubtitle;

  /// No description provided for @deleteAllDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Deletes ALL tasks, projects, notes, settings and automatic backups. This action CANNOT be undone.'**
  String get deleteAllDataSubtitle;

  /// No description provided for @storageDistribution.
  ///
  /// In en, this message translates to:
  /// **'Storage distribution'**
  String get storageDistribution;

  /// No description provided for @noStoredData.
  ///
  /// In en, this message translates to:
  /// **'No stored data'**
  String get noStoredData;

  /// No description provided for @cannotDeleteMetadata.
  ///
  /// In en, this message translates to:
  /// **'Metadata cannot be deleted individually'**
  String get cannotDeleteMetadata;

  /// No description provided for @deleteDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete data'**
  String get deleteDataTitle;

  /// No description provided for @restoreReplaceWarning.
  ///
  /// In en, this message translates to:
  /// **'This action will replace the current data with the selected file.'**
  String get restoreReplaceWarning;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @dataRestored.
  ///
  /// In en, this message translates to:
  /// **'Data restored'**
  String get dataRestored;

  /// No description provided for @deleteAllWarning.
  ///
  /// In en, this message translates to:
  /// **'This action will permanently delete all your tasks, projects, goals, notes, settings and automatic backups. You will not be able to recover them.'**
  String get deleteAllWarning;

  /// No description provided for @allDataDeleted.
  ///
  /// In en, this message translates to:
  /// **'All data has been deleted'**
  String get allDataDeleted;

  /// No description provided for @storageTitle.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storageTitle;

  /// No description provided for @storageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tap to see the breakdown'**
  String get storageSubtitle;

  /// No description provided for @manageSection.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get manageSection;

  /// No description provided for @deleteSectionConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete all files from \"{name}\"?\n\n({size})'**
  String deleteSectionConfirm(String name, String size);

  /// No description provided for @backupCreated.
  ///
  /// In en, this message translates to:
  /// **'Backup created. Share it or save it somewhere safe.'**
  String get backupCreated;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export the data. Please try again.'**
  String get exportFailed;

  /// No description provided for @restoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the backup. Check it and try again.'**
  String get restoreFailed;

  /// No description provided for @deleteDataFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the data. Please try again.'**
  String get deleteDataFailed;

  /// No description provided for @waitSecondsConfirm.
  ///
  /// In en, this message translates to:
  /// **'Wait {count} seconds to confirm'**
  String waitSecondsConfirm(int count);

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @older.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get older;

  /// No description provided for @noItemsOfType.
  ///
  /// In en, this message translates to:
  /// **'No items of this type'**
  String get noItemsOfType;

  /// No description provided for @deleteAllConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete all'**
  String get deleteAllConfirm;

  /// No description provided for @autoDeleteHint.
  ///
  /// In en, this message translates to:
  /// **'· 30-day auto-delete'**
  String get autoDeleteHint;

  /// No description provided for @searchTrashHint.
  ///
  /// In en, this message translates to:
  /// **'Search trash…'**
  String get searchTrashHint;

  /// No description provided for @deletePermanently.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get deletePermanently;

  /// No description provided for @noResultsForQuery.
  ///
  /// In en, this message translates to:
  /// **'No results for \"{query}\"'**
  String noResultsForQuery(String query);

  /// No description provided for @restoredItem.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" restored'**
  String restoredItem(String title);

  /// No description provided for @deleteItemsCount.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} item(s)'**
  String deleteItemsCount(int count);

  /// No description provided for @deleteItemsConfirm.
  ///
  /// In en, this message translates to:
  /// **'{count} item(s) will be permanently deleted. This action cannot be undone.'**
  String deleteItemsConfirm(int count);

  /// No description provided for @emptyTrashCount.
  ///
  /// In en, this message translates to:
  /// **'{count} item(s) will be permanently deleted:'**
  String emptyTrashCount(int count);

  /// No description provided for @permanentDeleteConfirmOne.
  ///
  /// In en, this message translates to:
  /// **'This will permanently delete \"{title}\". This action cannot be undone.'**
  String permanentDeleteConfirmOne(String title);

  /// No description provided for @onboardingLastTitle.
  ///
  /// In en, this message translates to:
  /// **'Customize your Experience'**
  String get onboardingLastTitle;

  /// No description provided for @parkingTabActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get parkingTabActive;

  /// No description provided for @parkingTabHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get parkingTabHistory;

  /// No description provided for @parkingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Record where you parked and walk back to your car stress-free'**
  String get parkingSubtitle;

  /// No description provided for @parkingRegister.
  ///
  /// In en, this message translates to:
  /// **'Record parking'**
  String get parkingRegister;

  /// No description provided for @parkingEmptyActive.
  ///
  /// In en, this message translates to:
  /// **'No active parking sessions'**
  String get parkingEmptyActive;

  /// No description provided for @parkingEmptyActiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Record your parking spot so you never lose it'**
  String get parkingEmptyActiveSubtitle;

  /// No description provided for @parkingEmptyHistory.
  ///
  /// In en, this message translates to:
  /// **'No history'**
  String get parkingEmptyHistory;

  /// No description provided for @parkingEmptyHistorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your finished parking sessions will appear here'**
  String get parkingEmptyHistorySubtitle;

  /// No description provided for @parkingDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete parking session'**
  String get parkingDeleteTitle;

  /// No description provided for @parkingFinishTitle.
  ///
  /// In en, this message translates to:
  /// **'Finish parking session'**
  String get parkingFinishTitle;

  /// No description provided for @parkingFinishQuestion.
  ///
  /// In en, this message translates to:
  /// **'Are you back at your vehicle?'**
  String get parkingFinishQuestion;

  /// No description provided for @parkingFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get parkingFinish;

  /// No description provided for @unknownLocation.
  ///
  /// In en, this message translates to:
  /// **'Unknown location'**
  String get unknownLocation;

  /// No description provided for @currentLocation.
  ///
  /// In en, this message translates to:
  /// **'Current location'**
  String get currentLocation;

  /// No description provided for @parkingVehicleSection.
  ///
  /// In en, this message translates to:
  /// **'Vehicle status'**
  String get parkingVehicleSection;

  /// No description provided for @parkingDetailsSection.
  ///
  /// In en, this message translates to:
  /// **'Additional details'**
  String get parkingDetailsSection;

  /// No description provided for @parkingDetectingLocation.
  ///
  /// In en, this message translates to:
  /// **'Detecting location…'**
  String get parkingDetectingLocation;

  /// No description provided for @parkingInteractiveMap.
  ///
  /// In en, this message translates to:
  /// **'Interactive map'**
  String get parkingInteractiveMap;

  /// No description provided for @parkingLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get parkingLocation;

  /// No description provided for @parkingGettingAddress.
  ///
  /// In en, this message translates to:
  /// **'Getting address…'**
  String get parkingGettingAddress;

  /// No description provided for @parkingAddPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get parkingAddPhoto;

  /// No description provided for @parkingSelectOption.
  ///
  /// In en, this message translates to:
  /// **'Select an option'**
  String get parkingSelectOption;

  /// No description provided for @parkingCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get parkingCamera;

  /// No description provided for @parkingGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get parkingGallery;

  /// No description provided for @parkingPhotoOptional.
  ///
  /// In en, this message translates to:
  /// **'Photo (optional)'**
  String get parkingPhotoOptional;

  /// No description provided for @parkingAddVehiclePhoto.
  ///
  /// In en, this message translates to:
  /// **'Add a photo of your vehicle'**
  String get parkingAddVehiclePhoto;

  /// No description provided for @parkingTapToAdd.
  ///
  /// In en, this message translates to:
  /// **'Tap to add'**
  String get parkingTapToAdd;

  /// No description provided for @parkingSpotHint.
  ///
  /// In en, this message translates to:
  /// **'Spot / area (e.g. A12, basement 2)'**
  String get parkingSpotHint;

  /// No description provided for @parkingPlateHint.
  ///
  /// In en, this message translates to:
  /// **'License plate (optional)'**
  String get parkingPlateHint;

  /// No description provided for @parkingSave.
  ///
  /// In en, this message translates to:
  /// **'Save parking session'**
  String get parkingSave;

  /// No description provided for @parkingDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Parking details'**
  String get parkingDetailTitle;

  /// No description provided for @parkingParked.
  ///
  /// In en, this message translates to:
  /// **'Parked'**
  String get parkingParked;

  /// No description provided for @parkingFinished.
  ///
  /// In en, this message translates to:
  /// **'Parking finished'**
  String get parkingFinished;

  /// No description provided for @parkingLive.
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get parkingLive;

  /// No description provided for @parkingAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get parkingAddress;

  /// No description provided for @parkingParkedAt.
  ///
  /// In en, this message translates to:
  /// **'Parked at'**
  String get parkingParkedAt;

  /// No description provided for @parkingFinishedAt.
  ///
  /// In en, this message translates to:
  /// **'Finished at'**
  String get parkingFinishedAt;

  /// No description provided for @parkingSpot.
  ///
  /// In en, this message translates to:
  /// **'Spot'**
  String get parkingSpot;

  /// No description provided for @parkingPlate.
  ///
  /// In en, this message translates to:
  /// **'License plate'**
  String get parkingPlate;

  /// No description provided for @parkingVehiclePhoto.
  ///
  /// In en, this message translates to:
  /// **'Vehicle photo'**
  String get parkingVehiclePhoto;

  /// No description provided for @parkingDeleteRecord.
  ///
  /// In en, this message translates to:
  /// **'Delete record'**
  String get parkingDeleteRecord;

  /// No description provided for @parkingTitle.
  ///
  /// In en, this message translates to:
  /// **'Parking'**
  String get parkingTitle;

  /// No description provided for @timeAgoMinute.
  ///
  /// In en, this message translates to:
  /// **'1 minute ago'**
  String get timeAgoMinute;

  /// No description provided for @timeAgoHour.
  ///
  /// In en, this message translates to:
  /// **'1 hour ago'**
  String get timeAgoHour;

  /// No description provided for @timeAgoDay.
  ///
  /// In en, this message translates to:
  /// **'1 day ago'**
  String get timeAgoDay;

  /// No description provided for @timeAgoWeek.
  ///
  /// In en, this message translates to:
  /// **'1 week ago'**
  String get timeAgoWeek;

  /// No description provided for @expired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get expired;

  /// No description provided for @expiresToday.
  ///
  /// In en, this message translates to:
  /// **'Expires today'**
  String get expiresToday;

  /// No description provided for @expiresTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Expires tomorrow'**
  String get expiresTomorrow;

  /// No description provided for @timeAgoMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} minutes ago'**
  String timeAgoMinutes(int count);

  /// No description provided for @timeAgoHours.
  ///
  /// In en, this message translates to:
  /// **'{count} hours ago'**
  String timeAgoHours(int count);

  /// No description provided for @timeAgoDays.
  ///
  /// In en, this message translates to:
  /// **'{count} days ago'**
  String timeAgoDays(int count);

  /// No description provided for @timeAgoWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count} weeks ago'**
  String timeAgoWeeks(int count);

  /// No description provided for @expiresInDays.
  ///
  /// In en, this message translates to:
  /// **'Expires in {count} days'**
  String expiresInDays(int count);

  /// No description provided for @projectDeadline.
  ///
  /// In en, this message translates to:
  /// **'Deadline'**
  String get projectDeadline;

  /// No description provided for @projectAreas.
  ///
  /// In en, this message translates to:
  /// **'Areas'**
  String get projectAreas;

  /// No description provided for @fieldPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get fieldPinned;

  /// No description provided for @transactionLabel.
  ///
  /// In en, this message translates to:
  /// **'Transaction'**
  String get transactionLabel;

  /// No description provided for @pdfGeneratedBy.
  ///
  /// In en, this message translates to:
  /// **'Generated by SGI - Second Brain App'**
  String get pdfGeneratedBy;

  /// No description provided for @pdfReportSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get pdfReportSummary;

  /// No description provided for @pdfReportMetadata.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get pdfReportMetadata;

  /// No description provided for @pdfReportNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get pdfReportNotSet;

  /// No description provided for @pdfReportAttachments.
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get pdfReportAttachments;

  /// No description provided for @pdfReportConfidential.
  ///
  /// In en, this message translates to:
  /// **'Confidential'**
  String get pdfReportConfidential;

  /// No description provided for @pdfReportDateRange.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get pdfReportDateRange;

  /// No description provided for @pdfReportEntryCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No entries} =1{1 entry} other{{count} entries}}'**
  String pdfReportEntryCount(int count);

  /// No description provided for @pdfReportAverageRating.
  ///
  /// In en, this message translates to:
  /// **'Average rating'**
  String get pdfReportAverageRating;

  /// No description provided for @pdfReportBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get pdfReportBalance;

  /// No description provided for @pdfReportGeneratedOn.
  ///
  /// In en, this message translates to:
  /// **'Generated on {date}'**
  String pdfReportGeneratedOn(String date);

  /// No description provided for @pdfReportPageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {total}'**
  String pdfReportPageOf(int current, int total);

  /// No description provided for @pdfReportDisclaimerTitle.
  ///
  /// In en, this message translates to:
  /// **'Notice'**
  String get pdfReportDisclaimerTitle;

  /// No description provided for @pdfReportDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'This document was generated automatically by SGI from the data stored on this device. It may contain personal and confidential information; share it only with the intended recipients. SGI does not verify the accuracy or currency of the data entered by the user.'**
  String get pdfReportDisclaimer;

  /// No description provided for @financeDateRange.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get financeDateRange;

  /// No description provided for @financeMonthlyBalance.
  ///
  /// In en, this message translates to:
  /// **'Monthly balance {year}'**
  String financeMonthlyBalance(String year);

  /// No description provided for @eventTypeSectionPredefined.
  ///
  /// In en, this message translates to:
  /// **'Predefined'**
  String get eventTypeSectionPredefined;

  /// No description provided for @eventTypeResetDefaults.
  ///
  /// In en, this message translates to:
  /// **'Reset to defaults'**
  String get eventTypeResetDefaults;

  /// No description provided for @eventTypeManageTitle.
  ///
  /// In en, this message translates to:
  /// **'Manage event types'**
  String get eventTypeManageTitle;

  /// No description provided for @eventTypeEmpty.
  ///
  /// In en, this message translates to:
  /// **'No event types'**
  String get eventTypeEmpty;

  /// No description provided for @eventTypeDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete type'**
  String get eventTypeDeleteTitle;

  /// No description provided for @eventTypeDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String eventTypeDeleteConfirm(String name);

  /// No description provided for @eventTypeResetTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset types'**
  String get eventTypeResetTitle;

  /// No description provided for @eventTypeResetWarning.
  ///
  /// In en, this message translates to:
  /// **'Custom types and changes to the predefined ones will be lost.'**
  String get eventTypeResetWarning;

  /// No description provided for @eventTypeEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit type'**
  String get eventTypeEditTitle;

  /// No description provided for @eventTypeNameHint.
  ///
  /// In en, this message translates to:
  /// **'Type name'**
  String get eventTypeNameHint;

  /// No description provided for @eventTypeDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get eventTypeDescriptionHint;

  /// No description provided for @eventTypeMonochromeIcon.
  ///
  /// In en, this message translates to:
  /// **'Monochrome icon'**
  String get eventTypeMonochromeIcon;

  /// No description provided for @eventTypeNotificationsEnabled.
  ///
  /// In en, this message translates to:
  /// **'Notifications enabled'**
  String get eventTypeNotificationsEnabled;

  /// No description provided for @eventTypeLeadTime.
  ///
  /// In en, this message translates to:
  /// **'Lead time'**
  String get eventTypeLeadTime;

  /// No description provided for @eventTypeSound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get eventTypeSound;

  /// No description provided for @eventTypeRespectQuietHours.
  ///
  /// In en, this message translates to:
  /// **'Respect quiet hours'**
  String get eventTypeRespectQuietHours;

  /// No description provided for @eventTypeRemindSameDay.
  ///
  /// In en, this message translates to:
  /// **'Remind the same day'**
  String get eventTypeRemindSameDay;

  /// No description provided for @eventTypeAdditionalReminders.
  ///
  /// In en, this message translates to:
  /// **'Additional reminders'**
  String get eventTypeAdditionalReminders;

  /// No description provided for @eventTypeChooseIcon.
  ///
  /// In en, this message translates to:
  /// **'Choose an icon'**
  String get eventTypeChooseIcon;

  /// No description provided for @eventTypeAddReminder.
  ///
  /// In en, this message translates to:
  /// **'Add reminder'**
  String get eventTypeAddReminder;

  /// No description provided for @eventTypeDurationOneDay.
  ///
  /// In en, this message translates to:
  /// **'1 day'**
  String get eventTypeDurationOneDay;

  /// No description provided for @eventTypeDurationDays.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String eventTypeDurationDays(int count);

  /// No description provided for @eventTypeSoundDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get eventTypeSoundDefault;

  /// No description provided for @eventTypeSoundSilent.
  ///
  /// In en, this message translates to:
  /// **'Silent'**
  String get eventTypeSoundSilent;

  /// No description provided for @eventTypeSoundVibration.
  ///
  /// In en, this message translates to:
  /// **'Vibration'**
  String get eventTypeSoundVibration;

  /// No description provided for @eventTypeSoundRingtone.
  ///
  /// In en, this message translates to:
  /// **'Tone'**
  String get eventTypeSoundRingtone;

  /// No description provided for @eventTypeChooseColor.
  ///
  /// In en, this message translates to:
  /// **'Choose a color'**
  String get eventTypeChooseColor;

  /// No description provided for @eventTypeSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get eventTypeSelect;

  /// No description provided for @mapGpsDisabled.
  ///
  /// In en, this message translates to:
  /// **'GPS is turned off. Turn it on to use this feature'**
  String get mapGpsDisabled;

  /// No description provided for @mapPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Location permission denied. Turn it on in Settings > Permissions'**
  String get mapPermissionDenied;

  /// No description provided for @mapPermissionDeniedForever.
  ///
  /// In en, this message translates to:
  /// **'Location permission denied permanently. To use it, go to Settings > App permissions and turn it on'**
  String get mapPermissionDeniedForever;

  /// No description provided for @mapLocationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not get your location. Check that location permissions are enabled'**
  String get mapLocationUnavailable;

  /// No description provided for @mapSelectLocation.
  ///
  /// In en, this message translates to:
  /// **'Select location'**
  String get mapSelectLocation;

  /// No description provided for @mapSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search for a place...'**
  String get mapSearchHint;

  /// No description provided for @mapOpenInGoogleMaps.
  ///
  /// In en, this message translates to:
  /// **'Tap to open in Google Maps'**
  String get mapOpenInGoogleMaps;

  /// No description provided for @mapGettingLocation.
  ///
  /// In en, this message translates to:
  /// **'Getting location...'**
  String get mapGettingLocation;

  /// No description provided for @mapConnectionError.
  ///
  /// In en, this message translates to:
  /// **'Connection error. Check your internet connection and try again'**
  String get mapConnectionError;

  /// No description provided for @mapNoResultsHint.
  ///
  /// In en, this message translates to:
  /// **'No results. Try another term'**
  String get mapNoResultsHint;

  /// No description provided for @fileOpenExternally.
  ///
  /// In en, this message translates to:
  /// **'Open externally'**
  String get fileOpenExternally;

  /// No description provided for @fileReadError.
  ///
  /// In en, this message translates to:
  /// **'Could not read the file'**
  String get fileReadError;

  /// No description provided for @fileOpenWithApp.
  ///
  /// In en, this message translates to:
  /// **'Open with an external app'**
  String get fileOpenWithApp;

  /// No description provided for @fileCannotPreview.
  ///
  /// In en, this message translates to:
  /// **'This file cannot be displayed'**
  String get fileCannotPreview;

  /// No description provided for @fileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This file is too large to open here. You can still share it externally.'**
  String get fileTooLarge;

  /// No description provided for @attachmentStorageFull.
  ///
  /// In en, this message translates to:
  /// **'There is not enough space for more attachments. Delete some to keep backups possible.'**
  String get attachmentStorageFull;

  /// No description provided for @fileOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the file. Please try again.'**
  String get fileOpenFailed;

  /// No description provided for @notifChannelTasksName.
  ///
  /// In en, this message translates to:
  /// **'Task reminders'**
  String get notifChannelTasksName;

  /// No description provided for @notifChannelTasksDesc.
  ///
  /// In en, this message translates to:
  /// **'Notifications when a task approaches its due date'**
  String get notifChannelTasksDesc;

  /// No description provided for @notifChannelSummaryName.
  ///
  /// In en, this message translates to:
  /// **'Daily summary'**
  String get notifChannelSummaryName;

  /// No description provided for @notifChannelSummaryDesc.
  ///
  /// In en, this message translates to:
  /// **'Daily task summary scheduled by the user'**
  String get notifChannelSummaryDesc;

  /// No description provided for @notifDefaultCustomTitle.
  ///
  /// In en, this message translates to:
  /// **'Reminder: {title}'**
  String notifDefaultCustomTitle(String title);

  /// No description provided for @notifDefaultCustomBody.
  ///
  /// In en, this message translates to:
  /// **'Due {time}.'**
  String notifDefaultCustomBody(String time);

  /// No description provided for @notifDefaultTwentyFourTitle.
  ///
  /// In en, this message translates to:
  /// **'Due tomorrow: {title}'**
  String notifDefaultTwentyFourTitle(String title);

  /// No description provided for @notifDefaultTwentyFourBody.
  ///
  /// In en, this message translates to:
  /// **'The task is due on {date}.'**
  String notifDefaultTwentyFourBody(String date);

  /// No description provided for @notifDefaultOneHourTitle.
  ///
  /// In en, this message translates to:
  /// **'Due in 1 hour!: {title}'**
  String notifDefaultOneHourTitle(String title);

  /// No description provided for @notifDefaultOneHourBody.
  ///
  /// In en, this message translates to:
  /// **'You have little time left to complete this task'**
  String get notifDefaultOneHourBody;

  /// No description provided for @notifDefaultRecurringBody.
  ///
  /// In en, this message translates to:
  /// **'Due on {date}.'**
  String notifDefaultRecurringBody(String date);

  /// No description provided for @notifDefaultDailyTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily summary'**
  String get notifDefaultDailyTitle;

  /// No description provided for @notifDefaultDailyBodyWithTasks.
  ///
  /// In en, this message translates to:
  /// **'You have {count} task(s) for today'**
  String notifDefaultDailyBodyWithTasks(String count);

  /// No description provided for @notifDefaultDailyBodyNoTasks.
  ///
  /// In en, this message translates to:
  /// **'You have no pending tasks for today'**
  String get notifDefaultDailyBodyNoTasks;

  /// No description provided for @notifDefaultOverdueTitle.
  ///
  /// In en, this message translates to:
  /// **'Task overdue!: {title}'**
  String notifDefaultOverdueTitle(String title);

  /// No description provided for @notifDefaultOverdueBody.
  ///
  /// In en, this message translates to:
  /// **'This task was due on {date}.'**
  String notifDefaultOverdueBody(String date);

  /// No description provided for @notifDefaultEventBody.
  ///
  /// In en, this message translates to:
  /// **'The event starts on {date}.'**
  String notifDefaultEventBody(String date);

  /// No description provided for @notifPreviewTaskTitle.
  ///
  /// In en, this message translates to:
  /// **'Buy bread'**
  String get notifPreviewTaskTitle;

  /// No description provided for @notifPreviewDueTime.
  ///
  /// In en, this message translates to:
  /// **'in 2 hours'**
  String get notifPreviewDueTime;

  /// No description provided for @notifPreviewEventType.
  ///
  /// In en, this message translates to:
  /// **'Meeting'**
  String get notifPreviewEventType;

  /// No description provided for @notificationErrorEventCreate.
  ///
  /// In en, this message translates to:
  /// **'Could not create the event'**
  String get notificationErrorEventCreate;

  /// No description provided for @notificationErrorEventUpdate.
  ///
  /// In en, this message translates to:
  /// **'Could not update the event'**
  String get notificationErrorEventUpdate;

  /// No description provided for @notificationErrorEventFavorite.
  ///
  /// In en, this message translates to:
  /// **'Could not change the favorite status'**
  String get notificationErrorEventFavorite;

  /// No description provided for @notificationErrorEventDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the event'**
  String get notificationErrorEventDelete;

  /// No description provided for @notificationErrorEventRestore.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the event'**
  String get notificationErrorEventRestore;

  /// No description provided for @notificationErrorEventDeletePermanent.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the event permanently'**
  String get notificationErrorEventDeletePermanent;

  /// No description provided for @timeAgoShortMinute.
  ///
  /// In en, this message translates to:
  /// **'m'**
  String get timeAgoShortMinute;

  /// No description provided for @timeAgoShortHour.
  ///
  /// In en, this message translates to:
  /// **'h'**
  String get timeAgoShortHour;

  /// No description provided for @timeAgoShortDay.
  ///
  /// In en, this message translates to:
  /// **'d'**
  String get timeAgoShortDay;

  /// No description provided for @timeAgoShortWeek.
  ///
  /// In en, this message translates to:
  /// **'w'**
  String get timeAgoShortWeek;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @goBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get goBack;

  /// No description provided for @moreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get moreOptions;

  /// No description provided for @previousPeriod.
  ///
  /// In en, this message translates to:
  /// **'Previous period'**
  String get previousPeriod;

  /// No description provided for @nextPeriod.
  ///
  /// In en, this message translates to:
  /// **'Next period'**
  String get nextPeriod;

  /// No description provided for @notificationErrorTripCreate.
  ///
  /// In en, this message translates to:
  /// **'Could not create the trip'**
  String get notificationErrorTripCreate;

  /// No description provided for @notificationErrorTripUpdate.
  ///
  /// In en, this message translates to:
  /// **'Could not update the trip'**
  String get notificationErrorTripUpdate;

  /// No description provided for @notificationErrorTripStatus.
  ///
  /// In en, this message translates to:
  /// **'Could not change the trip status'**
  String get notificationErrorTripStatus;

  /// No description provided for @notificationErrorTripDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the trip'**
  String get notificationErrorTripDelete;

  /// No description provided for @notificationErrorParkingCreate.
  ///
  /// In en, this message translates to:
  /// **'Could not save the parking record'**
  String get notificationErrorParkingCreate;

  /// No description provided for @notificationErrorParkingFinish.
  ///
  /// In en, this message translates to:
  /// **'Could not finish the parking session'**
  String get notificationErrorParkingFinish;

  /// No description provided for @notificationErrorParkingUpdate.
  ///
  /// In en, this message translates to:
  /// **'Could not update the parking record'**
  String get notificationErrorParkingUpdate;

  /// No description provided for @notificationErrorParkingDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the parking record'**
  String get notificationErrorParkingDelete;

  /// No description provided for @notificationErrorProjectCreate.
  ///
  /// In en, this message translates to:
  /// **'Could not create the project'**
  String get notificationErrorProjectCreate;

  /// No description provided for @notificationErrorProjectUpdate.
  ///
  /// In en, this message translates to:
  /// **'Could not update the project'**
  String get notificationErrorProjectUpdate;

  /// No description provided for @notificationErrorProjectFavorite.
  ///
  /// In en, this message translates to:
  /// **'Could not change the favorite status'**
  String get notificationErrorProjectFavorite;

  /// No description provided for @notificationErrorProjectDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the project'**
  String get notificationErrorProjectDelete;

  /// No description provided for @notificationErrorProjectRestore.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the project'**
  String get notificationErrorProjectRestore;

  /// No description provided for @notificationErrorProjectPermanentDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the project permanently'**
  String get notificationErrorProjectPermanentDelete;

  /// No description provided for @notificationErrorGoalCreate.
  ///
  /// In en, this message translates to:
  /// **'Could not create the goal'**
  String get notificationErrorGoalCreate;

  /// No description provided for @notificationErrorGoalUpdate.
  ///
  /// In en, this message translates to:
  /// **'Could not update the goal'**
  String get notificationErrorGoalUpdate;

  /// No description provided for @notificationErrorGoalFavorite.
  ///
  /// In en, this message translates to:
  /// **'Could not change the favorite status'**
  String get notificationErrorGoalFavorite;

  /// No description provided for @notificationErrorGoalDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the goal'**
  String get notificationErrorGoalDelete;

  /// No description provided for @notificationErrorGoalRestore.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the goal'**
  String get notificationErrorGoalRestore;

  /// No description provided for @notificationErrorGoalPermanentDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the goal permanently'**
  String get notificationErrorGoalPermanentDelete;

  /// No description provided for @notificationErrorMediaCreate.
  ///
  /// In en, this message translates to:
  /// **'Could not add the movie/series'**
  String get notificationErrorMediaCreate;

  /// No description provided for @notificationErrorMediaUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update failed'**
  String get notificationErrorMediaUpdate;

  /// No description provided for @notificationErrorMediaDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete failed'**
  String get notificationErrorMediaDelete;

  /// No description provided for @notificationErrorGameCreate.
  ///
  /// In en, this message translates to:
  /// **'Could not add the game'**
  String get notificationErrorGameCreate;

  /// No description provided for @notificationErrorGameUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update failed'**
  String get notificationErrorGameUpdate;

  /// No description provided for @notificationErrorGameDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete failed'**
  String get notificationErrorGameDelete;

  /// No description provided for @notificationErrorDiaryCreate.
  ///
  /// In en, this message translates to:
  /// **'Could not create the diary entry'**
  String get notificationErrorDiaryCreate;

  /// No description provided for @notificationErrorDiaryUpdate.
  ///
  /// In en, this message translates to:
  /// **'Could not update the diary entry'**
  String get notificationErrorDiaryUpdate;

  /// No description provided for @notificationErrorDiaryDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the diary entry'**
  String get notificationErrorDiaryDelete;

  /// No description provided for @notificationErrorBookCreate.
  ///
  /// In en, this message translates to:
  /// **'Could not add the book'**
  String get notificationErrorBookCreate;

  /// No description provided for @notificationErrorBookUpdate.
  ///
  /// In en, this message translates to:
  /// **'Could not update the book'**
  String get notificationErrorBookUpdate;

  /// No description provided for @notificationErrorBookDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the book'**
  String get notificationErrorBookDelete;

  /// No description provided for @notificationErrorTransactionCreate.
  ///
  /// In en, this message translates to:
  /// **'Could not create the transaction'**
  String get notificationErrorTransactionCreate;

  /// No description provided for @notificationErrorTransactionUpdate.
  ///
  /// In en, this message translates to:
  /// **'Could not update the transaction'**
  String get notificationErrorTransactionUpdate;

  /// No description provided for @notificationErrorTransactionDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Could not duplicate the transaction'**
  String get notificationErrorTransactionDuplicate;

  /// No description provided for @notificationErrorTransactionFavorite.
  ///
  /// In en, this message translates to:
  /// **'Could not change the favorite status'**
  String get notificationErrorTransactionFavorite;

  /// No description provided for @notificationErrorRecurringCreate.
  ///
  /// In en, this message translates to:
  /// **'Could not create the recurring transaction'**
  String get notificationErrorRecurringCreate;

  /// No description provided for @notificationErrorRecurringUpdate.
  ///
  /// In en, this message translates to:
  /// **'Could not update the recurring transaction'**
  String get notificationErrorRecurringUpdate;

  /// No description provided for @goalNotFound.
  ///
  /// In en, this message translates to:
  /// **'Goal not found'**
  String get goalNotFound;

  /// No description provided for @eventNotFound.
  ///
  /// In en, this message translates to:
  /// **'Event not found'**
  String get eventNotFound;

  /// No description provided for @transactionNotFound.
  ///
  /// In en, this message translates to:
  /// **'Transaction not found'**
  String get transactionNotFound;

  /// No description provided for @recurringTransactionNotFound.
  ///
  /// In en, this message translates to:
  /// **'Recurring transaction not found'**
  String get recurringTransactionNotFound;

  /// No description provided for @eventCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} (copy)'**
  String eventCopyTitle(String name);

  /// No description provided for @notificationErrorDashboardCompute.
  ///
  /// In en, this message translates to:
  /// **'Could not compute the dashboard data'**
  String get notificationErrorDashboardCompute;

  /// No description provided for @goalCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} (copy)'**
  String goalCopyTitle(String name);

  /// No description provided for @paginationRange.
  ///
  /// In en, this message translates to:
  /// **'{start}-{end} of {total}'**
  String paginationRange(int start, int end, int total);

  /// No description provided for @paginationItemsPerPage.
  ///
  /// In en, this message translates to:
  /// **'Items per page'**
  String get paginationItemsPerPage;

  /// No description provided for @removeFromRecent.
  ///
  /// In en, this message translates to:
  /// **'Remove from recent'**
  String get removeFromRecent;

  /// No description provided for @selectProject.
  ///
  /// In en, this message translates to:
  /// **'Select project'**
  String get selectProject;

  /// No description provided for @searchProjectHint.
  ///
  /// In en, this message translates to:
  /// **'Search for a project...'**
  String get searchProjectHint;

  /// No description provided for @noteWithNotebook.
  ///
  /// In en, this message translates to:
  /// **'Note · {notebook}'**
  String noteWithNotebook(String notebook);

  /// No description provided for @goalWithHorizon.
  ///
  /// In en, this message translates to:
  /// **'Goal · {horizon}'**
  String goalWithHorizon(String horizon);

  /// No description provided for @notificationTypeSuccess.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get notificationTypeSuccess;

  /// No description provided for @notificationTypeInfo.
  ///
  /// In en, this message translates to:
  /// **'Information'**
  String get notificationTypeInfo;

  /// No description provided for @notificationTypeWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get notificationTypeWarning;

  /// No description provided for @errorBoundaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorBoundaryTitle;

  /// No description provided for @errorDialogDetails.
  ///
  /// In en, this message translates to:
  /// **'Technical details'**
  String get errorDialogDetails;

  /// No description provided for @errorDialogDetailsNote.
  ///
  /// In en, this message translates to:
  /// **'This information stays on the device. It is included in the report only if you choose to send it.'**
  String get errorDialogDetailsNote;

  /// No description provided for @errorDialogType.
  ///
  /// In en, this message translates to:
  /// **'Type: {type}'**
  String errorDialogType(String type);

  /// No description provided for @errorDialogMessage.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get errorDialogMessage;

  /// No description provided for @errorDialogStackTrace.
  ///
  /// In en, this message translates to:
  /// **'Stack trace'**
  String get errorDialogStackTrace;

  /// No description provided for @errorDialogContext.
  ///
  /// In en, this message translates to:
  /// **'Context'**
  String get errorDialogContext;

  /// No description provided for @errorDialogNoTechnicalInfo.
  ///
  /// In en, this message translates to:
  /// **'No additional technical information is available.'**
  String get errorDialogNoTechnicalInfo;

  /// No description provided for @errorDialogSendReport.
  ///
  /// In en, this message translates to:
  /// **'Report the problem'**
  String get errorDialogSendReport;

  /// No description provided for @errorDialogSendReportHelp.
  ///
  /// In en, this message translates to:
  /// **'Your email app will open with the description and technical trace. You can review the message before sending it.'**
  String get errorDialogSendReportHelp;

  /// No description provided for @errorReportEmailSubject.
  ///
  /// In en, this message translates to:
  /// **'SGI error report · {id}'**
  String errorReportEmailSubject(String id);

  /// No description provided for @errorReportEmailGreeting.
  ///
  /// In en, this message translates to:
  /// **'Hello,'**
  String get errorReportEmailGreeting;

  /// No description provided for @errorReportEmailIntro.
  ///
  /// In en, this message translates to:
  /// **'SGI recorded an unexpected error. I am sending the report so it can be reviewed.'**
  String get errorReportEmailIntro;

  /// No description provided for @errorReportEmailPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'What were you doing when the error occurred:'**
  String get errorReportEmailPlaceholder;

  /// No description provided for @errorReportEmailDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Error information'**
  String get errorReportEmailDetailsTitle;

  /// No description provided for @errorReportEmailErrorType.
  ///
  /// In en, this message translates to:
  /// **'Error type'**
  String get errorReportEmailErrorType;

  /// No description provided for @errorReportEmailDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get errorReportEmailDescription;

  /// No description provided for @errorReportEmailStack.
  ///
  /// In en, this message translates to:
  /// **'Technical trace'**
  String get errorReportEmailStack;

  /// No description provided for @errorReportEmailApp.
  ///
  /// In en, this message translates to:
  /// **'Application'**
  String get errorReportEmailApp;

  /// No description provided for @errorReportEmailPlatform.
  ///
  /// In en, this message translates to:
  /// **'Platform'**
  String get errorReportEmailPlatform;

  /// No description provided for @tripSearchPhotos.
  ///
  /// In en, this message translates to:
  /// **'Search photos'**
  String get tripSearchPhotos;

  /// No description provided for @tripSearchPhotosHint.
  ///
  /// In en, this message translates to:
  /// **'Place to search photos...'**
  String get tripSearchPhotosHint;

  /// No description provided for @tripSearchingPhotos.
  ///
  /// In en, this message translates to:
  /// **'Searching for photos...'**
  String get tripSearchingPhotos;

  /// No description provided for @tripSearchMore.
  ///
  /// In en, this message translates to:
  /// **'Search more'**
  String get tripSearchMore;

  /// No description provided for @tripLoadMorePhotos.
  ///
  /// In en, this message translates to:
  /// **'Load more photos'**
  String get tripLoadMorePhotos;

  /// No description provided for @tripPhotosEmpty.
  ///
  /// In en, this message translates to:
  /// **'No photos yet. You can save the trip anyway or retry the search.'**
  String get tripPhotosEmpty;

  /// No description provided for @tripDestinationHint.
  ///
  /// In en, this message translates to:
  /// **'Type or search a destination'**
  String get tripDestinationHint;

  /// No description provided for @tripViewOnGoogleMaps.
  ///
  /// In en, this message translates to:
  /// **'View on Google Maps'**
  String get tripViewOnGoogleMaps;

  /// No description provided for @tripNotFound.
  ///
  /// In en, this message translates to:
  /// **'Trip not found'**
  String get tripNotFound;

  /// No description provided for @tripNoDestination.
  ///
  /// In en, this message translates to:
  /// **'No destination'**
  String get tripNoDestination;

  /// No description provided for @tripDestinationUnspecified.
  ///
  /// In en, this message translates to:
  /// **'Destination not specified'**
  String get tripDestinationUnspecified;

  /// No description provided for @tripsEmptyUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Plan your next adventure'**
  String get tripsEmptyUpcoming;

  /// No description provided for @tripsEmptyCompleted.
  ///
  /// In en, this message translates to:
  /// **'Your completed trips will show up here'**
  String get tripsEmptyCompleted;

  /// No description provided for @readingTimeUnderMinute.
  ///
  /// In en, this message translates to:
  /// **'< 1 min'**
  String get readingTimeUnderMinute;

  /// No description provided for @readingTimeMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String readingTimeMinutes(int count);

  /// No description provided for @addTagHint.
  ///
  /// In en, this message translates to:
  /// **'Add tag...'**
  String get addTagHint;

  /// No description provided for @moreItems.
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String moreItems(int count);

  /// No description provided for @searchFieldHint.
  ///
  /// In en, this message translates to:
  /// **'Search everything'**
  String get searchFieldHint;

  /// No description provided for @searchRecentTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get searchRecentTitle;

  /// No description provided for @searchEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Search your whole knowledge base'**
  String get searchEmptyTitle;

  /// No description provided for @searchScopeHint.
  ///
  /// In en, this message translates to:
  /// **'Tasks, projects, diary, events, books, media, trips and finance'**
  String get searchScopeHint;

  /// No description provided for @searchShowAllResults.
  ///
  /// In en, this message translates to:
  /// **'Show all results'**
  String get searchShowAllResults;

  /// No description provided for @searchClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get searchClearAll;

  /// No description provided for @searchViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get searchViewAll;

  /// No description provided for @searchViewLess.
  ///
  /// In en, this message translates to:
  /// **'View less'**
  String get searchViewLess;

  /// No description provided for @searchCategoryDiaryNotes.
  ///
  /// In en, this message translates to:
  /// **'Diary & Notes'**
  String get searchCategoryDiaryNotes;

  /// No description provided for @searchCategoryBooksMedia.
  ///
  /// In en, this message translates to:
  /// **'Books & Media'**
  String get searchCategoryBooksMedia;

  /// No description provided for @searchOperatorType.
  ///
  /// In en, this message translates to:
  /// **'type:'**
  String get searchOperatorType;

  /// No description provided for @searchOperatorTag.
  ///
  /// In en, this message translates to:
  /// **'tag:'**
  String get searchOperatorTag;

  /// No description provided for @searchOperatorStatus.
  ///
  /// In en, this message translates to:
  /// **'status:'**
  String get searchOperatorStatus;

  /// No description provided for @searchOperatorLinked.
  ///
  /// In en, this message translates to:
  /// **'linked:'**
  String get searchOperatorLinked;

  /// No description provided for @searchOperatorBefore.
  ///
  /// In en, this message translates to:
  /// **'before:'**
  String get searchOperatorBefore;

  /// No description provided for @searchOperatorAfter.
  ///
  /// In en, this message translates to:
  /// **'after:'**
  String get searchOperatorAfter;

  /// No description provided for @searchOperatorOn.
  ///
  /// In en, this message translates to:
  /// **'on:'**
  String get searchOperatorOn;

  /// No description provided for @searchFilterCategory.
  ///
  /// In en, this message translates to:
  /// **'Filter by category'**
  String get searchFilterCategory;

  /// No description provided for @searchLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Show more results'**
  String get searchLoadMore;

  /// No description provided for @searchLinkedTo.
  ///
  /// In en, this message translates to:
  /// **'Linked to'**
  String get searchLinkedTo;

  /// No description provided for @searchBeforeDate.
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get searchBeforeDate;

  /// No description provided for @searchAfterDate.
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get searchAfterDate;

  /// No description provided for @searchOnDate.
  ///
  /// In en, this message translates to:
  /// **'On date'**
  String get searchOnDate;

  /// No description provided for @searchAny.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get searchAny;

  /// No description provided for @searchNoTags.
  ///
  /// In en, this message translates to:
  /// **'No tags created yet'**
  String get searchNoTags;

  /// No description provided for @parkingDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete this parking record?'**
  String get parkingDeleteMessage;

  /// No description provided for @parkingConditionsHint.
  ///
  /// In en, this message translates to:
  /// **'What condition did you leave it in?\nE.g. next to a street light, windows down, bay no...'**
  String get parkingConditionsHint;

  /// No description provided for @lockUnlockReason.
  ///
  /// In en, this message translates to:
  /// **'Unlock SGI'**
  String get lockUnlockReason;

  /// No description provided for @lockEnterPin.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN'**
  String get lockEnterPin;

  /// No description provided for @extraFilters.
  ///
  /// In en, this message translates to:
  /// **'Extra filters'**
  String get extraFilters;

  /// No description provided for @trashEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Items you delete will show up here.\nThey are permanently removed after 30 days.'**
  String get trashEmptySubtitle;

  /// No description provided for @trashItemSingular.
  ///
  /// In en, this message translates to:
  /// **'item'**
  String get trashItemSingular;

  /// No description provided for @trashItemPlural.
  ///
  /// In en, this message translates to:
  /// **'items'**
  String get trashItemPlural;

  /// No description provided for @diaryExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Diary export'**
  String get diaryExportTitle;

  /// No description provided for @exportedOn.
  ///
  /// In en, this message translates to:
  /// **'Exported on'**
  String get exportedOn;

  /// No description provided for @moodLabel.
  ///
  /// In en, this message translates to:
  /// **'Mood'**
  String get moodLabel;

  /// No description provided for @ratingLabel.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get ratingLabel;

  /// No description provided for @markAsDone.
  ///
  /// In en, this message translates to:
  /// **'Mark as done'**
  String get markAsDone;

  /// No description provided for @markAsPending.
  ///
  /// In en, this message translates to:
  /// **'Mark as pending'**
  String get markAsPending;

  /// No description provided for @myLocation.
  ///
  /// In en, this message translates to:
  /// **'Use my location'**
  String get myLocation;

  /// No description provided for @addTag.
  ///
  /// In en, this message translates to:
  /// **'Add tag'**
  String get addTag;

  /// No description provided for @previousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get previousPage;

  /// No description provided for @nextPage.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get nextPage;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @deselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect'**
  String get deselectAll;

  /// No description provided for @previousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get previousMonth;

  /// No description provided for @nextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get nextMonth;

  /// No description provided for @selectMonth.
  ///
  /// In en, this message translates to:
  /// **'Choose month or year'**
  String get selectMonth;

  /// No description provided for @pinEntry.
  ///
  /// In en, this message translates to:
  /// **'Pin entry'**
  String get pinEntry;

  /// No description provided for @eventTypeNameBirthday.
  ///
  /// In en, this message translates to:
  /// **'Birthday'**
  String get eventTypeNameBirthday;

  /// No description provided for @eventTypeNameAppointment.
  ///
  /// In en, this message translates to:
  /// **'Appointment'**
  String get eventTypeNameAppointment;

  /// No description provided for @eventTypeNameMeeting.
  ///
  /// In en, this message translates to:
  /// **'Meeting'**
  String get eventTypeNameMeeting;

  /// No description provided for @eventTypeNameReminder.
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get eventTypeNameReminder;

  /// No description provided for @eventTypeNamePersonal.
  ///
  /// In en, this message translates to:
  /// **'Personal'**
  String get eventTypeNamePersonal;

  /// No description provided for @eventTypeNameHoliday.
  ///
  /// In en, this message translates to:
  /// **'Holiday'**
  String get eventTypeNameHoliday;

  /// No description provided for @eventTypeNameTravel.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get eventTypeNameTravel;

  /// No description provided for @eventTypeNameHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get eventTypeNameHealth;

  /// No description provided for @eventTypeNameSocial.
  ///
  /// In en, this message translates to:
  /// **'Social'**
  String get eventTypeNameSocial;

  /// No description provided for @eventTypeNameOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get eventTypeNameOther;

  /// No description provided for @eventTypeDescBirthday.
  ///
  /// In en, this message translates to:
  /// **'Birthdays of family and friends'**
  String get eventTypeDescBirthday;

  /// No description provided for @eventTypeDescAppointment.
  ///
  /// In en, this message translates to:
  /// **'Medical appointments, personal meetings'**
  String get eventTypeDescAppointment;

  /// No description provided for @eventTypeDescMeeting.
  ///
  /// In en, this message translates to:
  /// **'Work or study meetings'**
  String get eventTypeDescMeeting;

  /// No description provided for @eventTypeDescReminder.
  ///
  /// In en, this message translates to:
  /// **'Personal reminders'**
  String get eventTypeDescReminder;

  /// No description provided for @eventTypeDescPersonal.
  ///
  /// In en, this message translates to:
  /// **'Personal events'**
  String get eventTypeDescPersonal;

  /// No description provided for @eventTypeDescHoliday.
  ///
  /// In en, this message translates to:
  /// **'Holidays and celebrations'**
  String get eventTypeDescHoliday;

  /// No description provided for @eventTypeDescTravel.
  ///
  /// In en, this message translates to:
  /// **'Trips and commutes'**
  String get eventTypeDescTravel;

  /// No description provided for @eventTypeDescHealth.
  ///
  /// In en, this message translates to:
  /// **'Medical appointments, medication, exercise'**
  String get eventTypeDescHealth;

  /// No description provided for @eventTypeDescSocial.
  ///
  /// In en, this message translates to:
  /// **'Social events and gatherings'**
  String get eventTypeDescSocial;

  /// No description provided for @eventTypeDescOther.
  ///
  /// In en, this message translates to:
  /// **'Other events'**
  String get eventTypeDescOther;

  /// No description provided for @tasksCount.
  ///
  /// In en, this message translates to:
  /// **'{count} tasks'**
  String tasksCount(int count);

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @pinIncorrectRetry.
  ///
  /// In en, this message translates to:
  /// **'Incorrect PIN. Try again.'**
  String get pinIncorrectRetry;

  /// No description provided for @pinTryAgainInSeconds.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in {seconds} s.'**
  String pinTryAgainInSeconds(int seconds);

  /// No description provided for @loadingInitFailed.
  ///
  /// In en, this message translates to:
  /// **'Error during initialization'**
  String get loadingInitFailed;

  /// No description provided for @currencyNameUSD.
  ///
  /// In en, this message translates to:
  /// **'US Dollar'**
  String get currencyNameUSD;

  /// No description provided for @currencyNameEUR.
  ///
  /// In en, this message translates to:
  /// **'Euro'**
  String get currencyNameEUR;

  /// No description provided for @currencyNameGBP.
  ///
  /// In en, this message translates to:
  /// **'British Pound'**
  String get currencyNameGBP;

  /// No description provided for @currencyNameJPY.
  ///
  /// In en, this message translates to:
  /// **'Japanese Yen'**
  String get currencyNameJPY;

  /// No description provided for @currencyNameKRW.
  ///
  /// In en, this message translates to:
  /// **'South Korean Won'**
  String get currencyNameKRW;

  /// No description provided for @currencyNameRUB.
  ///
  /// In en, this message translates to:
  /// **'Russian Ruble'**
  String get currencyNameRUB;

  /// No description provided for @currencyNameINR.
  ///
  /// In en, this message translates to:
  /// **'Indian Rupee'**
  String get currencyNameINR;

  /// No description provided for @currencyNameBRL.
  ///
  /// In en, this message translates to:
  /// **'Brazilian Real'**
  String get currencyNameBRL;

  /// No description provided for @currencyNameMXN.
  ///
  /// In en, this message translates to:
  /// **'Mexican Peso'**
  String get currencyNameMXN;

  /// No description provided for @currencyNamePEN.
  ///
  /// In en, this message translates to:
  /// **'Peruvian Sol'**
  String get currencyNamePEN;

  /// No description provided for @format.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get format;

  /// No description provided for @view.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get view;

  /// No description provided for @photos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get photos;

  /// No description provided for @coverPhoto.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get coverPhoto;

  /// No description provided for @statusDistribution.
  ///
  /// In en, this message translates to:
  /// **'Distribution by status'**
  String get statusDistribution;

  /// No description provided for @tripDates.
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get tripDates;

  /// No description provided for @notificationDueDaysIn.
  ///
  /// In en, this message translates to:
  /// **'in {count} day(s)'**
  String notificationDueDaysIn(int count);

  /// No description provided for @notificationDueHoursIn.
  ///
  /// In en, this message translates to:
  /// **'in {count} hour(s)'**
  String notificationDueHoursIn(int count);

  /// No description provided for @notificationDueMinutesIn.
  ///
  /// In en, this message translates to:
  /// **'in {count} minute(s)'**
  String notificationDueMinutesIn(int count);

  /// No description provided for @loadErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Your data could not be loaded'**
  String get loadErrorTitle;

  /// No description provided for @loadErrorBody.
  ///
  /// In en, this message translates to:
  /// **'The stored information is still on this device and has not been modified. Retry to load it again.'**
  String get loadErrorBody;

  /// No description provided for @loadErrorRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get loadErrorRetry;

  /// No description provided for @entityGoneTitle.
  ///
  /// In en, this message translates to:
  /// **'This goal is no longer available'**
  String get entityGoneTitle;

  /// No description provided for @entityGoneBody.
  ///
  /// In en, this message translates to:
  /// **'It may have been deleted from another screen.'**
  String get entityGoneBody;

  /// No description provided for @moveToTrashNamed.
  ///
  /// In en, this message translates to:
  /// **'Move \"{name}\" to the trash? You can restore it later.'**
  String moveToTrashNamed(String name);

  /// No description provided for @tasksDeleted.
  ///
  /// In en, this message translates to:
  /// **'{count} task(s) deleted'**
  String tasksDeleted(int count);

  /// No description provided for @saveBlockedUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Not saved: your stored data could not be read.'**
  String get saveBlockedUnreadable;

  /// No description provided for @itemGoneTitle.
  ///
  /// In en, this message translates to:
  /// **'This item is no longer available'**
  String get itemGoneTitle;

  /// No description provided for @itemGoneBody.
  ///
  /// In en, this message translates to:
  /// **'It may have been deleted from another screen.'**
  String get itemGoneBody;

  /// No description provided for @saving.
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get saving;

  /// No description provided for @bookDeleted.
  ///
  /// In en, this message translates to:
  /// **'Book deleted'**
  String get bookDeleted;

  /// No description provided for @mediaDeleted.
  ///
  /// In en, this message translates to:
  /// **'Media deleted'**
  String get mediaDeleted;

  /// No description provided for @gamesDeleted.
  ///
  /// In en, this message translates to:
  /// **'Game deleted'**
  String get gamesDeleted;

  /// No description provided for @eventDeleted.
  ///
  /// In en, this message translates to:
  /// **'Event deleted'**
  String get eventDeleted;

  /// No description provided for @parkingDeleted.
  ///
  /// In en, this message translates to:
  /// **'Parking record deleted'**
  String get parkingDeleted;

  /// No description provided for @financeCategoryDeleted.
  ///
  /// In en, this message translates to:
  /// **'Category deleted'**
  String get financeCategoryDeleted;

  /// No description provided for @backupPassphraseTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup passphrase'**
  String get backupPassphraseTitle;

  /// No description provided for @backupPassphraseHelp.
  ///
  /// In en, this message translates to:
  /// **'This passphrase encrypts the backup so it can be restored on another device. Use at least 12 characters and keep it somewhere safe; it cannot be recovered if lost.'**
  String get backupPassphraseHelp;

  /// No description provided for @backupPassphraseField.
  ///
  /// In en, this message translates to:
  /// **'Passphrase'**
  String get backupPassphraseField;

  /// No description provided for @backupPassphraseConfirmField.
  ///
  /// In en, this message translates to:
  /// **'Confirm passphrase'**
  String get backupPassphraseConfirmField;

  /// No description provided for @backupPassphraseTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least 12 characters.'**
  String get backupPassphraseTooShort;

  /// No description provided for @backupPassphraseMismatch.
  ///
  /// In en, this message translates to:
  /// **'The passphrases do not match.'**
  String get backupPassphraseMismatch;

  /// No description provided for @restoreEncryptedBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore an encrypted backup'**
  String get restoreEncryptedBackup;

  /// No description provided for @missingLocalEncryptionKey.
  ///
  /// In en, this message translates to:
  /// **'SGI found protected data, but this device no longer has the key needed to read it. Restore a password-protected portable backup to recover your data. The selected backup will replace the inaccessible local data.'**
  String get missingLocalEncryptionKey;

  /// No description provided for @storageRecoveryRequired.
  ///
  /// In en, this message translates to:
  /// **'SGI could not safely load some stored data. Retry, or restore an earlier backup if the problem continues. Restoring replaces the local data.'**
  String get storageRecoveryRequired;

  /// No description provided for @restoreSameDeviceBackupHelp.
  ///
  /// In en, this message translates to:
  /// **'Automatic backups can only be restored on this device while its local encryption key is available.'**
  String get restoreSameDeviceBackupHelp;

  /// No description provided for @noSameDeviceBackups.
  ///
  /// In en, this message translates to:
  /// **'No same-device backups are available.'**
  String get noSameDeviceBackups;

  /// No description provided for @restoreBackupConfirm.
  ///
  /// In en, this message translates to:
  /// **'Restore the backup from {date} ({size})? This will replace the current data.'**
  String restoreBackupConfirm(String date, String size);

  /// No description provided for @backupStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Automatic backup'**
  String get backupStatusTitle;

  /// No description provided for @backupStatusLast.
  ///
  /// In en, this message translates to:
  /// **'Last backup: {date} · {size}'**
  String backupStatusLast(String date, String size);

  /// No description provided for @backupStatusCount.
  ///
  /// In en, this message translates to:
  /// **'{count} of {max} backups kept'**
  String backupStatusCount(int count, int max);

  /// No description provided for @backupStatusEmpty.
  ///
  /// In en, this message translates to:
  /// **'No automatic backups yet. SGI creates one a day when you open the app.'**
  String get backupStatusEmpty;

  /// No description provided for @backupStatusStale.
  ///
  /// In en, this message translates to:
  /// **'The last backup is over 2 days old. It will be renewed the next time you open the app.'**
  String get backupStatusStale;

  /// No description provided for @backupStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read the backup status.'**
  String get backupStatusFailed;

  /// No description provided for @backupStatusAutomaticFailed.
  ///
  /// In en, this message translates to:
  /// **'The last automatic backup did not finish. The data may be larger than the backup limit or the device may be out of space. Open Export to create a portable copy now.'**
  String get backupStatusAutomaticFailed;

  /// No description provided for @backupSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Backups'**
  String get backupSectionTitle;

  /// No description provided for @dangerZoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Danger zone'**
  String get dangerZoneTitle;

  /// No description provided for @storageSectionDeleted.
  ///
  /// In en, this message translates to:
  /// **'{name} deleted'**
  String storageSectionDeleted(String name);

  /// No description provided for @chooseBackupFile.
  ///
  /// In en, this message translates to:
  /// **'Choose a backup file'**
  String get chooseBackupFile;

  /// No description provided for @notificationPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'To receive task reminders, allow notifications for SGI in your system settings.'**
  String get notificationPermissionDenied;

  /// No description provided for @backupPassphraseRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the passphrase used to create this backup.'**
  String get backupPassphraseRequired;

  /// No description provided for @backupPassphraseRestoreHelp.
  ///
  /// In en, this message translates to:
  /// **'Enter the passphrase you used when creating this backup. Older backups may use fewer than 12 characters.'**
  String get backupPassphraseRestoreHelp;

  /// No description provided for @unexpectedErrorBody.
  ///
  /// In en, this message translates to:
  /// **'An error occurred. Please try again later and, if it persists, contact the developer.'**
  String get unexpectedErrorBody;

  /// No description provided for @errorReference.
  ///
  /// In en, this message translates to:
  /// **'Reference: {id}'**
  String errorReference(String id);

  /// No description provided for @preferencesDashboardSection.
  ///
  /// In en, this message translates to:
  /// **'Dashboard sections'**
  String get preferencesDashboardSection;

  /// No description provided for @preferencesDashboardVisibilityHint.
  ///
  /// In en, this message translates to:
  /// **'Show or hide this section on your dashboard.'**
  String get preferencesDashboardVisibilityHint;

  /// No description provided for @dashboardCalendar.
  ///
  /// In en, this message translates to:
  /// **'Week calendar'**
  String get dashboardCalendar;

  /// No description provided for @dashboardTimeline.
  ///
  /// In en, this message translates to:
  /// **'Daily timeline'**
  String get dashboardTimeline;

  /// No description provided for @dashboardStats.
  ///
  /// In en, this message translates to:
  /// **'Statistics cards'**
  String get dashboardStats;

  /// No description provided for @dashboardSparkline.
  ///
  /// In en, this message translates to:
  /// **'Productivity trend'**
  String get dashboardSparkline;

  /// No description provided for @dashboardHeatmap.
  ///
  /// In en, this message translates to:
  /// **'Activity heatmap'**
  String get dashboardHeatmap;

  /// No description provided for @dashboardTaskStatus.
  ///
  /// In en, this message translates to:
  /// **'Task status chart'**
  String get dashboardTaskStatus;

  /// No description provided for @dashboardWeeklyActivity.
  ///
  /// In en, this message translates to:
  /// **'Weekly activity chart'**
  String get dashboardWeeklyActivity;

  /// No description provided for @dashboardOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue tasks'**
  String get dashboardOverdue;

  /// No description provided for @dashboardRecentNotes.
  ///
  /// In en, this message translates to:
  /// **'Recent notes'**
  String get dashboardRecentNotes;

  /// No description provided for @dashboardModuleOverview.
  ///
  /// In en, this message translates to:
  /// **'Module overview'**
  String get dashboardModuleOverview;

  /// No description provided for @dashboardModuleOverviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The state of SGI at a glance.'**
  String get dashboardModuleOverviewSubtitle;

  /// No description provided for @dashboardModuleLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get dashboardModuleLoading;

  /// No description provided for @dashboardModuleEmpty.
  ///
  /// In en, this message translates to:
  /// **'No records yet'**
  String get dashboardModuleEmpty;

  /// No description provided for @dashboardFinanceBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get dashboardFinanceBalance;

  /// No description provided for @dashboardFinanceIncome.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get dashboardFinanceIncome;

  /// No description provided for @dashboardFinanceExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get dashboardFinanceExpenses;

  /// No description provided for @dashboardModuleOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{count} of {total}'**
  String dashboardModuleOfTotal(int count, int total);

  /// No description provided for @dashboardModuleEntries.
  ///
  /// In en, this message translates to:
  /// **'entries'**
  String get dashboardModuleEntries;

  /// No description provided for @dashboardModuleReading.
  ///
  /// In en, this message translates to:
  /// **'reading'**
  String get dashboardModuleReading;

  /// No description provided for @dashboardModuleInProgress.
  ///
  /// In en, this message translates to:
  /// **'in progress'**
  String get dashboardModuleInProgress;

  /// No description provided for @dashboardModuleEvents.
  ///
  /// In en, this message translates to:
  /// **'events'**
  String get dashboardModuleEvents;

  /// No description provided for @dashboardModuleThisWeek.
  ///
  /// In en, this message translates to:
  /// **'this week'**
  String get dashboardModuleThisWeek;

  /// No description provided for @dashboardModuleUpcoming.
  ///
  /// In en, this message translates to:
  /// **'upcoming'**
  String get dashboardModuleUpcoming;

  /// No description provided for @dashboardModuleSessions.
  ///
  /// In en, this message translates to:
  /// **'sessions'**
  String get dashboardModuleSessions;

  /// No description provided for @dashboardModuleDosesToday.
  ///
  /// In en, this message translates to:
  /// **'doses today'**
  String get dashboardModuleDosesToday;

  /// No description provided for @dashboardDiaryWords.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 word this month} other{{count} words this month}}'**
  String dashboardDiaryWords(int count);

  /// No description provided for @dashboardGymMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min this week'**
  String dashboardGymMinutes(int count);

  /// No description provided for @dashboardMedicationsWeek.
  ///
  /// In en, this message translates to:
  /// **'{count} this week'**
  String dashboardMedicationsWeek(int count);

  /// No description provided for @financeDeleteRecurringTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete recurring rule?'**
  String get financeDeleteRecurringTitle;

  /// No description provided for @financeDeleteRecurringConfirm.
  ///
  /// In en, this message translates to:
  /// **'This stops future transactions. Transactions already created will be kept.'**
  String get financeDeleteRecurringConfirm;

  /// No description provided for @financeInvalidInterval.
  ///
  /// In en, this message translates to:
  /// **'Enter a repeat interval of at least 1.'**
  String get financeInvalidInterval;

  /// No description provided for @financeEndDateBeforeStart.
  ///
  /// In en, this message translates to:
  /// **'The end date must be on or after the start date.'**
  String get financeEndDateBeforeStart;

  /// No description provided for @rescheduleTask.
  ///
  /// In en, this message translates to:
  /// **'Reschedule task'**
  String get rescheduleTask;

  /// No description provided for @dragTaskHint.
  ///
  /// In en, this message translates to:
  /// **'Drag this task to My Day or a time block'**
  String get dragTaskHint;

  /// No description provided for @projectTemplateSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Use a project template'**
  String get projectTemplateSectionTitle;

  /// No description provided for @projectTemplateBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse templates'**
  String get projectTemplateBrowse;

  /// No description provided for @projectTemplateSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Built-in project templates'**
  String get projectTemplateSheetTitle;

  /// No description provided for @projectTemplateSummary.
  ///
  /// In en, this message translates to:
  /// **'Tasks: {taskCount} • Milestones: {milestoneCount}'**
  String projectTemplateSummary(int taskCount, int milestoneCount);

  /// No description provided for @projectTemplateTasks.
  ///
  /// In en, this message translates to:
  /// **'Starting tasks'**
  String get projectTemplateTasks;

  /// No description provided for @projectTemplateChange.
  ///
  /// In en, this message translates to:
  /// **'Change template'**
  String get projectTemplateChange;

  /// No description provided for @projectTemplateRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove template'**
  String get projectTemplateRemove;

  /// No description provided for @taskMilestone.
  ///
  /// In en, this message translates to:
  /// **'Milestone'**
  String get taskMilestone;

  /// No description provided for @projectTemplateLaunchName.
  ///
  /// In en, this message translates to:
  /// **'Product launch'**
  String get projectTemplateLaunchName;

  /// No description provided for @projectTemplateLaunchObjective.
  ///
  /// In en, this message translates to:
  /// **'Define the scope and prepare the materials for a clear launch.'**
  String get projectTemplateLaunchObjective;

  /// No description provided for @projectTemplateLaunchTag.
  ///
  /// In en, this message translates to:
  /// **'Launch'**
  String get projectTemplateLaunchTag;

  /// No description provided for @projectTemplateLaunchScopeTask.
  ///
  /// In en, this message translates to:
  /// **'Define the scope and outcome'**
  String get projectTemplateLaunchScopeTask;

  /// No description provided for @projectTemplateLaunchMaterialsTask.
  ///
  /// In en, this message translates to:
  /// **'Prepare the launch materials'**
  String get projectTemplateLaunchMaterialsTask;

  /// No description provided for @projectTemplateLaunchReviewTask.
  ///
  /// In en, this message translates to:
  /// **'Review the launch'**
  String get projectTemplateLaunchReviewTask;

  /// No description provided for @projectTemplateLearningName.
  ///
  /// In en, this message translates to:
  /// **'Learning plan'**
  String get projectTemplateLearningName;

  /// No description provided for @projectTemplateLearningObjective.
  ///
  /// In en, this message translates to:
  /// **'Build a steady path from a learning goal to a demonstrable skill.'**
  String get projectTemplateLearningObjective;

  /// No description provided for @projectTemplateLearningTag.
  ///
  /// In en, this message translates to:
  /// **'Learning'**
  String get projectTemplateLearningTag;

  /// No description provided for @projectTemplateLearningGoalTask.
  ///
  /// In en, this message translates to:
  /// **'Choose a learning outcome'**
  String get projectTemplateLearningGoalTask;

  /// No description provided for @projectTemplateLearningResourcesTask.
  ///
  /// In en, this message translates to:
  /// **'Gather resources and plan practice'**
  String get projectTemplateLearningResourcesTask;

  /// No description provided for @projectTemplateLearningDemonstrateTask.
  ///
  /// In en, this message translates to:
  /// **'Demonstrate the new skill'**
  String get projectTemplateLearningDemonstrateTask;

  /// No description provided for @projectTemplateEventName.
  ///
  /// In en, this message translates to:
  /// **'Event plan'**
  String get projectTemplateEventName;

  /// No description provided for @projectTemplateEventObjective.
  ///
  /// In en, this message translates to:
  /// **'Plan the event from audience and date through delivery.'**
  String get projectTemplateEventObjective;

  /// No description provided for @projectTemplateEventTag.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get projectTemplateEventTag;

  /// No description provided for @projectTemplateEventScopeTask.
  ///
  /// In en, this message translates to:
  /// **'Set the date, audience, and budget'**
  String get projectTemplateEventScopeTask;

  /// No description provided for @projectTemplateEventLogisticsTask.
  ///
  /// In en, this message translates to:
  /// **'Coordinate the venue and logistics'**
  String get projectTemplateEventLogisticsTask;

  /// No description provided for @projectTemplateEventHostTask.
  ///
  /// In en, this message translates to:
  /// **'Host the event'**
  String get projectTemplateEventHostTask;

  /// No description provided for @settingsHomeLayout.
  ///
  /// In en, this message translates to:
  /// **'Home screen & navigation'**
  String get settingsHomeLayout;

  /// No description provided for @settingsHomeLayoutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose dashboard sections and arrange navigation tabs'**
  String get settingsHomeLayoutSubtitle;

  /// No description provided for @settingsLanguageRegion.
  ///
  /// In en, this message translates to:
  /// **'Language & region'**
  String get settingsLanguageRegion;

  /// No description provided for @settingsLanguageRegionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Language, currency, calendar country and holidays'**
  String get settingsLanguageRegionSubtitle;

  /// No description provided for @settingsAccessibilityInteractions.
  ///
  /// In en, this message translates to:
  /// **'Accessibility & interaction'**
  String get settingsAccessibilityInteractions;

  /// No description provided for @settingsAccessibilityInteractionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Text size, motion and haptic feedback'**
  String get settingsAccessibilityInteractionsSubtitle;

  /// No description provided for @settingsBehavior.
  ///
  /// In en, this message translates to:
  /// **'Behavior'**
  String get settingsBehavior;

  /// No description provided for @settingsBehaviorSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Loading effects, message duration and default views'**
  String get settingsBehaviorSubtitle;

  /// No description provided for @settingsLayout.
  ///
  /// In en, this message translates to:
  /// **'Layout & navigation'**
  String get settingsLayout;

  /// No description provided for @settingsScreenDefaults.
  ///
  /// In en, this message translates to:
  /// **'Default views & sorting'**
  String get settingsScreenDefaults;

  /// No description provided for @settingsInterfaceSection.
  ///
  /// In en, this message translates to:
  /// **'Interface'**
  String get settingsInterfaceSection;

  /// No description provided for @settingsResumeLastTab.
  ///
  /// In en, this message translates to:
  /// **'Resume the last tab'**
  String get settingsResumeLastTab;

  /// No description provided for @settingsResumeLastTabSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Open the app on the module you were last using'**
  String get settingsResumeLastTabSubtitle;

  /// No description provided for @settingsCompactCollectionHeaders.
  ///
  /// In en, this message translates to:
  /// **'Compact list headers'**
  String get settingsCompactCollectionHeaders;

  /// No description provided for @settingsCompactCollectionHeadersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start list screens with the search and filters collapsed'**
  String get settingsCompactCollectionHeadersSubtitle;

  /// No description provided for @settingsShimmer.
  ///
  /// In en, this message translates to:
  /// **'Loading shimmer'**
  String get settingsShimmer;

  /// No description provided for @settingsNotesAutosave.
  ///
  /// In en, this message translates to:
  /// **'Notes autosave'**
  String get settingsNotesAutosave;

  /// No description provided for @settingsNotesAutosaveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save note edits automatically every few seconds'**
  String get settingsNotesAutosaveSubtitle;

  /// No description provided for @notesAutosaveOnHint.
  ///
  /// In en, this message translates to:
  /// **'Autosave is on. You can change it in Settings > Behavior.'**
  String get notesAutosaveOnHint;

  /// No description provided for @settingsShimmerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Animate placeholder cards while content loads'**
  String get settingsShimmerSubtitle;

  /// No description provided for @settingsToastDuration.
  ///
  /// In en, this message translates to:
  /// **'Message duration'**
  String get settingsToastDuration;

  /// No description provided for @settingsToastDurationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How long temporary messages (success, warnings and info) stay visible'**
  String get settingsToastDurationSubtitle;

  /// No description provided for @settingsSuccessMessages.
  ///
  /// In en, this message translates to:
  /// **'Success messages'**
  String get settingsSuccessMessages;

  /// No description provided for @settingsSuccessMessagesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm completed actions. Notices, warnings and errors are always shown'**
  String get settingsSuccessMessagesSubtitle;

  /// No description provided for @settingsMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages and alerts'**
  String get settingsMessages;

  /// No description provided for @settingsMessagesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Success messages, duration and notifications'**
  String get settingsMessagesSubtitle;

  /// No description provided for @agendaView.
  ///
  /// In en, this message translates to:
  /// **'Agenda view'**
  String get agendaView;

  /// No description provided for @tasksListView.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get tasksListView;

  /// No description provided for @tasksAgendaView.
  ///
  /// In en, this message translates to:
  /// **'Agenda'**
  String get tasksAgendaView;

  /// No description provided for @settingsSeconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String settingsSeconds(int seconds);

  /// No description provided for @settingsViewBoard.
  ///
  /// In en, this message translates to:
  /// **'Board view'**
  String get settingsViewBoard;

  /// No description provided for @settingsSortUpdated.
  ///
  /// In en, this message translates to:
  /// **'Last updated'**
  String get settingsSortUpdated;

  /// No description provided for @settingsTabsVisibleCount.
  ///
  /// In en, this message translates to:
  /// **'{visible} of {total} tabs'**
  String settingsTabsVisibleCount(int visible, int total);

  /// No description provided for @stateOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get stateOn;

  /// No description provided for @stateOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get stateOff;

  /// No description provided for @settingsFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get settingsFormat;

  /// No description provided for @settingsWeekStart.
  ///
  /// In en, this message translates to:
  /// **'First day of the week'**
  String get settingsWeekStart;

  /// No description provided for @settingsWeekStartSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The calendar grid starts on this day'**
  String get settingsWeekStartSubtitle;

  /// No description provided for @settingsDateFormat.
  ///
  /// In en, this message translates to:
  /// **'Date format'**
  String get settingsDateFormat;

  /// No description provided for @settingsDateFormatSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Order used when writing dates'**
  String get settingsDateFormatSubtitle;

  /// No description provided for @settingsDateFormatDayFirst.
  ///
  /// In en, this message translates to:
  /// **'Day first (05/10/2026)'**
  String get settingsDateFormatDayFirst;

  /// No description provided for @settingsDateFormatMonthFirst.
  ///
  /// In en, this message translates to:
  /// **'Month first (10/05/2026)'**
  String get settingsDateFormatMonthFirst;

  /// No description provided for @settingsDateFormatIso.
  ///
  /// In en, this message translates to:
  /// **'ISO (2026-10-05)'**
  String get settingsDateFormatIso;

  /// No description provided for @settingsTime24h.
  ///
  /// In en, this message translates to:
  /// **'24-hour clock'**
  String get settingsTime24h;

  /// No description provided for @settingsTime24hSubtitle.
  ///
  /// In en, this message translates to:
  /// **'14:30 instead of 2:30 PM'**
  String get settingsTime24hSubtitle;

  /// No description provided for @settingsMoneySymbolPosition.
  ///
  /// In en, this message translates to:
  /// **'Currency symbol'**
  String get settingsMoneySymbolPosition;

  /// No description provided for @settingsMoneySymbolPositionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Where the symbol goes in amounts'**
  String get settingsMoneySymbolPositionSubtitle;

  /// No description provided for @settingsMoneySymbolBefore.
  ///
  /// In en, this message translates to:
  /// **'Before the amount'**
  String get settingsMoneySymbolBefore;

  /// No description provided for @settingsMoneySymbolAfter.
  ///
  /// In en, this message translates to:
  /// **'After the amount'**
  String get settingsMoneySymbolAfter;

  /// No description provided for @settingsMoneyDecimals.
  ///
  /// In en, this message translates to:
  /// **'Decimal places'**
  String get settingsMoneyDecimals;

  /// No description provided for @settingsMoneyDecimalsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Decimals shown in amounts'**
  String get settingsMoneyDecimalsSubtitle;

  /// No description provided for @settingsPrivacySubtitle.
  ///
  /// In en, this message translates to:
  /// **'App lock and privacy options'**
  String get settingsPrivacySubtitle;

  /// No description provided for @settingsHapticIntensity.
  ///
  /// In en, this message translates to:
  /// **'Haptic intensity'**
  String get settingsHapticIntensity;

  /// No description provided for @settingsHapticIntensitySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Adjust the strength of app vibrations'**
  String get settingsHapticIntensitySubtitle;

  /// No description provided for @settingsLanguageSelectSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose the language used throughout the app'**
  String get settingsLanguageSelectSubtitle;

  /// No description provided for @settingsCurrencySelectSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Currency symbol used in financial entries'**
  String get settingsCurrencySelectSubtitle;

  /// No description provided for @preferencesDashboardOrderTitle.
  ///
  /// In en, this message translates to:
  /// **'Reorder dashboard sections'**
  String get preferencesDashboardOrderTitle;

  /// No description provided for @preferencesDashboardOrderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Drag the handle to set your preferred order'**
  String get preferencesDashboardOrderSubtitle;

  /// No description provided for @onboardingRegionTitle.
  ///
  /// In en, this message translates to:
  /// **'Set your region'**
  String get onboardingRegionTitle;

  /// No description provided for @onboardingRegionDesc.
  ///
  /// In en, this message translates to:
  /// **'Choose your country and currency. SGI uses them for local holidays and financial amounts; you can change them later in Settings.'**
  String get onboardingRegionDesc;

  /// No description provided for @taskSavedButReminderFailed.
  ///
  /// In en, this message translates to:
  /// **'The task was saved, but its reminders could not be scheduled.'**
  String get taskSavedButReminderFailed;

  /// No description provided for @restoredItemsCount.
  ///
  /// In en, this message translates to:
  /// **'Restored {count} items'**
  String restoredItemsCount(int count);

  /// No description provided for @diaryEntrySaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save this diary entry. Your changes are still here; please try again.'**
  String get diaryEntrySaveError;

  /// No description provided for @notificationErrorDiaryRestore.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the diary entry'**
  String get notificationErrorDiaryRestore;

  /// No description provided for @notificationErrorParkingRestore.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the parking record'**
  String get notificationErrorParkingRestore;

  /// No description provided for @notificationErrorTripRestore.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the trip'**
  String get notificationErrorTripRestore;

  /// No description provided for @notificationErrorRecurringDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the recurring transaction'**
  String get notificationErrorRecurringDelete;

  /// No description provided for @notificationErrorRecurringRestore.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the recurring transaction'**
  String get notificationErrorRecurringRestore;

  /// No description provided for @notificationErrorTagDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the tag'**
  String get notificationErrorTagDelete;

  /// No description provided for @notificationErrorTagRestore.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the tag'**
  String get notificationErrorTagRestore;

  /// No description provided for @tagDeleted.
  ///
  /// In en, this message translates to:
  /// **'Tag deleted'**
  String get tagDeleted;

  /// No description provided for @notificationErrorEventTypeDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the event type'**
  String get notificationErrorEventTypeDelete;

  /// No description provided for @notificationErrorEventTypeRestore.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the event type'**
  String get notificationErrorEventTypeRestore;

  /// No description provided for @notificationErrorEventTypeReset.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the default event types'**
  String get notificationErrorEventTypeReset;

  /// No description provided for @eventTypeDeleted.
  ///
  /// In en, this message translates to:
  /// **'Event type deleted'**
  String get eventTypeDeleted;

  /// No description provided for @notificationErrorTransactionDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the transaction'**
  String get notificationErrorTransactionDelete;

  /// No description provided for @notificationErrorTransactionRestore.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the transaction'**
  String get notificationErrorTransactionRestore;

  /// No description provided for @notificationErrorFinanceCategoryDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the category'**
  String get notificationErrorFinanceCategoryDelete;

  /// No description provided for @notificationErrorFinanceCategoryRestore.
  ///
  /// In en, this message translates to:
  /// **'Could not restore the category'**
  String get notificationErrorFinanceCategoryRestore;

  /// No description provided for @permanentlyDeletedItemsCount.
  ///
  /// In en, this message translates to:
  /// **'Permanently deleted {count} item(s)'**
  String permanentlyDeletedItemsCount(int count);

  /// No description provided for @permanentDeleteFailuresCount.
  ///
  /// In en, this message translates to:
  /// **'Could not permanently delete {count} item(s)'**
  String permanentDeleteFailuresCount(int count);

  /// No description provided for @eventTypeDefaultsRestored.
  ///
  /// In en, this message translates to:
  /// **'Event types reset to defaults'**
  String get eventTypeDefaultsRestored;

  /// No description provided for @notificationErrorEventTypeSave.
  ///
  /// In en, this message translates to:
  /// **'Could not save the event type'**
  String get notificationErrorEventTypeSave;

  /// No description provided for @provenanceSection.
  ///
  /// In en, this message translates to:
  /// **'Authorship and provenance'**
  String get provenanceSection;

  /// No description provided for @provenanceLicenseId.
  ///
  /// In en, this message translates to:
  /// **'License'**
  String get provenanceLicenseId;

  /// No description provided for @provenanceSourceCommit.
  ///
  /// In en, this message translates to:
  /// **'Source commit'**
  String get provenanceSourceCommit;

  /// No description provided for @provenanceFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Authorship fingerprint'**
  String get provenanceFingerprint;

  /// No description provided for @provenanceDevBuild.
  ///
  /// In en, this message translates to:
  /// **'Development build'**
  String get provenanceDevBuild;

  /// No description provided for @provenanceVerifyHint.
  ///
  /// In en, this message translates to:
  /// **'Verify offline: python3 scripts/verify_provenance.py --commit HEAD'**
  String get provenanceVerifyHint;

  /// No description provided for @unreadableDocumentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Unreadable documents'**
  String get unreadableDocumentsTitle;

  /// No description provided for @unreadableDocumentsMessage.
  ///
  /// In en, this message translates to:
  /// **'{count} document(s) are damaged or use an unreadable format and are not shown anywhere in the app. They have not been deleted. Restoring a backup made before the damage may recover them.'**
  String unreadableDocumentsMessage(int count);

  /// No description provided for @unreadableDocumentsHint.
  ///
  /// In en, this message translates to:
  /// **'Settings > Data > Data management > Restore backup'**
  String get unreadableDocumentsHint;

  /// No description provided for @settingsSectionTypography.
  ///
  /// In en, this message translates to:
  /// **'TYPOGRAPHY'**
  String get settingsSectionTypography;

  /// No description provided for @appearanceFontFamily.
  ///
  /// In en, this message translates to:
  /// **'Font family'**
  String get appearanceFontFamily;

  /// No description provided for @appearanceFontFamilySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Typeface used across the whole app'**
  String get appearanceFontFamilySubtitle;

  /// No description provided for @biometricLockTitle.
  ///
  /// In en, this message translates to:
  /// **'Biometric unlock'**
  String get biometricLockTitle;

  /// No description provided for @biometricLockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use your fingerprint or face instead of the PIN'**
  String get biometricLockSubtitle;

  /// No description provided for @biometricRequiresPin.
  ///
  /// In en, this message translates to:
  /// **'Set up a PIN first: it is the fallback when biometrics are unavailable'**
  String get biometricRequiresPin;

  /// No description provided for @biometricNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'No biometrics are set up on this device'**
  String get biometricNotAvailable;

  /// No description provided for @settingsDataSources.
  ///
  /// In en, this message translates to:
  /// **'Data sources'**
  String get settingsDataSources;

  /// No description provided for @settingsDataSourcesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Movies, books, locations and photos'**
  String get settingsDataSourcesSubtitle;

  /// No description provided for @dataSourcesMedia.
  ///
  /// In en, this message translates to:
  /// **'Movies and series'**
  String get dataSourcesMedia;

  /// No description provided for @dataSourcesMediaSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Catalogue used for search and covers'**
  String get dataSourcesMediaSubtitle;

  /// No description provided for @dataSourcesGames.
  ///
  /// In en, this message translates to:
  /// **'Video games'**
  String get dataSourcesGames;

  /// No description provided for @dataSourcesGamesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Game catalogue used for search and covers'**
  String get dataSourcesGamesSubtitle;

  /// No description provided for @dataSourcesCheapShark.
  ///
  /// In en, this message translates to:
  /// **'CheapShark (no key)'**
  String get dataSourcesCheapShark;

  /// No description provided for @dataSourcesRawg.
  ///
  /// In en, this message translates to:
  /// **'RAWG'**
  String get dataSourcesRawg;

  /// No description provided for @dataSourcesRawgKey.
  ///
  /// In en, this message translates to:
  /// **'RAWG API key'**
  String get dataSourcesRawgKey;

  /// No description provided for @dataSourcesRawgKeyHint.
  ///
  /// In en, this message translates to:
  /// **'rawg.io key; without it the search uses CheapShark'**
  String get dataSourcesRawgKeyHint;

  /// No description provided for @dataSourcesBooks.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get dataSourcesBooks;

  /// No description provided for @dataSourcesBooksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Catalogue used for search and covers'**
  String get dataSourcesBooksSubtitle;

  /// No description provided for @dataSourcesPlaces.
  ///
  /// In en, this message translates to:
  /// **'Locations'**
  String get dataSourcesPlaces;

  /// No description provided for @dataSourcesPlacesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Place search and reverse geocoding'**
  String get dataSourcesPlacesSubtitle;

  /// No description provided for @dataSourcesPhotos.
  ///
  /// In en, this message translates to:
  /// **'Place photos'**
  String get dataSourcesPhotos;

  /// No description provided for @dataSourcesPhotosSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Images shown in trips'**
  String get dataSourcesPhotosSubtitle;

  /// No description provided for @dataSourcesBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'TVmaze + IMDb (no key)'**
  String get dataSourcesBuiltIn;

  /// No description provided for @dataSourcesTmdb.
  ///
  /// In en, this message translates to:
  /// **'TMDB'**
  String get dataSourcesTmdb;

  /// No description provided for @dataSourcesOpenLibrary.
  ///
  /// In en, this message translates to:
  /// **'Open Library (no key)'**
  String get dataSourcesOpenLibrary;

  /// No description provided for @dataSourcesGoogleBooks.
  ///
  /// In en, this message translates to:
  /// **'Google Books'**
  String get dataSourcesGoogleBooks;

  /// No description provided for @dataSourcesNominatim.
  ///
  /// In en, this message translates to:
  /// **'Nominatim / OpenStreetMap (no key)'**
  String get dataSourcesNominatim;

  /// No description provided for @dataSourcesGooglePlaces.
  ///
  /// In en, this message translates to:
  /// **'Google Places'**
  String get dataSourcesGooglePlaces;

  /// No description provided for @dataSourcesWikimedia.
  ///
  /// In en, this message translates to:
  /// **'Wikimedia Commons (no key)'**
  String get dataSourcesWikimedia;

  /// No description provided for @dataSourcesGoogleCustomSearch.
  ///
  /// In en, this message translates to:
  /// **'Google Custom Search'**
  String get dataSourcesGoogleCustomSearch;

  /// No description provided for @dataSourcesTmdbKey.
  ///
  /// In en, this message translates to:
  /// **'TMDB API key'**
  String get dataSourcesTmdbKey;

  /// No description provided for @dataSourcesTmdbKeyHint.
  ///
  /// In en, this message translates to:
  /// **'TMDB v3 API key'**
  String get dataSourcesTmdbKeyHint;

  /// No description provided for @statsGamesTitle.
  ///
  /// In en, this message translates to:
  /// **'Games stats'**
  String get statsGamesTitle;

  /// No description provided for @statsTopPlatforms.
  ///
  /// In en, this message translates to:
  /// **'Most played platforms'**
  String get statsTopPlatforms;

  /// No description provided for @dataSourcesAttribution.
  ///
  /// In en, this message translates to:
  /// **'Series data: TVmaze (CC BY-SA) · Books: Open Library · Maps: © OpenStreetMap · Holidays: Nager.Date · Images: Wikimedia Commons.'**
  String get dataSourcesAttribution;

  /// No description provided for @dataSourcesAttributionLink.
  ///
  /// In en, this message translates to:
  /// **'TVmaze (CC BY-SA)'**
  String get dataSourcesAttributionLink;

  /// No description provided for @dataSourcesTmdbAttribution.
  ///
  /// In en, this message translates to:
  /// **'This product uses the TMDB API but is not endorsed or certified by TMDB.'**
  String get dataSourcesTmdbAttribution;

  /// No description provided for @dataSourcesTmdbAttributionLink.
  ///
  /// In en, this message translates to:
  /// **'TMDB'**
  String get dataSourcesTmdbAttributionLink;

  /// No description provided for @mediaTvmazeAttribution.
  ///
  /// In en, this message translates to:
  /// **'Series data: TVmaze (CC BY-SA)'**
  String get mediaTvmazeAttribution;

  /// No description provided for @dataSourcesGoogleBooksKey.
  ///
  /// In en, this message translates to:
  /// **'Google Books API key (optional)'**
  String get dataSourcesGoogleBooksKey;

  /// No description provided for @dataSourcesGoogleBooksKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Raises the request quota; search also works without a key'**
  String get dataSourcesGoogleBooksKeyHint;

  /// No description provided for @dataSourcesGooglePlacesKey.
  ///
  /// In en, this message translates to:
  /// **'Google Maps API key'**
  String get dataSourcesGooglePlacesKey;

  /// No description provided for @dataSourcesGooglePlacesKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Enable Places API (New) and Geocoding API'**
  String get dataSourcesGooglePlacesKeyHint;

  /// No description provided for @dataSourcesGoogleSearchKey.
  ///
  /// In en, this message translates to:
  /// **'Google Custom Search API key'**
  String get dataSourcesGoogleSearchKey;

  /// No description provided for @dataSourcesGoogleSearchKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Image search key'**
  String get dataSourcesGoogleSearchKeyHint;

  /// No description provided for @dataSourcesGoogleSearchEngineId.
  ///
  /// In en, this message translates to:
  /// **'Search engine ID (cx)'**
  String get dataSourcesGoogleSearchEngineId;

  /// No description provided for @dataSourcesGoogleSearchEngineIdHint.
  ///
  /// In en, this message translates to:
  /// **'Programmable Search Engine identifier'**
  String get dataSourcesGoogleSearchEngineIdHint;

  /// No description provided for @dataSourcesFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Free source'**
  String get dataSourcesFallbackTitle;

  /// No description provided for @dataSourcesFallbackNote.
  ///
  /// In en, this message translates to:
  /// **'If a selected provider has no key, SGI uses the free default source.'**
  String get dataSourcesFallbackNote;

  /// No description provided for @dataSourcesKeysNote.
  ///
  /// In en, this message translates to:
  /// **'Keys are stored encrypted on this device. They are not sent to SGI servers.'**
  String get dataSourcesKeysNote;

  /// No description provided for @licenseViewerTitle.
  ///
  /// In en, this message translates to:
  /// **'License'**
  String get licenseViewerTitle;

  /// No description provided for @licenseCoverEyebrow.
  ///
  /// In en, this message translates to:
  /// **'App license'**
  String get licenseCoverEyebrow;

  /// No description provided for @licenseCoverKind.
  ///
  /// In en, this message translates to:
  /// **'Standard license · PolyForm Project'**
  String get licenseCoverKind;

  /// No description provided for @licenseCopyrightLabel.
  ///
  /// In en, this message translates to:
  /// **'Copyright'**
  String get licenseCopyrightLabel;

  /// No description provided for @licenseSourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get licenseSourceLabel;

  /// No description provided for @licenseOfficialText.
  ///
  /// In en, this message translates to:
  /// **'Official text'**
  String get licenseOfficialText;

  /// No description provided for @licenseOfficialTextNote.
  ///
  /// In en, this message translates to:
  /// **'Reproduced without additions or modifications.'**
  String get licenseOfficialTextNote;

  /// No description provided for @licenseAllowedTitle.
  ///
  /// In en, this message translates to:
  /// **'Permitted'**
  String get licenseAllowedTitle;

  /// No description provided for @licenseAllowedItems.
  ///
  /// In en, this message translates to:
  /// **'Read, study and audit the code\nUse the app for noncommercial purposes\nPersonal research, experiments, private entertainment and hobbies\nUse by charities, schools, public research, health, safety and government bodies\nMake changes and share copies for noncommercial purposes, keeping the license and Required Notice'**
  String get licenseAllowedItems;

  /// No description provided for @licenseForbiddenTitle.
  ///
  /// In en, this message translates to:
  /// **'Not permitted'**
  String get licenseForbiddenTitle;

  /// No description provided for @licenseForbiddenItems.
  ///
  /// In en, this message translates to:
  /// **'Use it for commercial purposes\nSublicense or transfer your rights\nDistribute copies without the license and Required Notice\nRemove copyright or SPDX notices'**
  String get licenseForbiddenItems;

  /// No description provided for @licenseLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'The license text could not be loaded.'**
  String get licenseLoadFailed;

  /// No description provided for @helpSlideScrollHint.
  ///
  /// In en, this message translates to:
  /// **'Scroll the screenshot to see the whole screen'**
  String get helpSlideScrollHint;

  /// No description provided for @restoreBackupPreviewLoading.
  ///
  /// In en, this message translates to:
  /// **'Reading the backup…'**
  String get restoreBackupPreviewLoading;

  /// No description provided for @restoreBackupPreviewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The backup contents could not be read. Restoring will verify them before replacing any data.'**
  String get restoreBackupPreviewUnavailable;

  /// No description provided for @restoreBackupPreview.
  ///
  /// In en, this message translates to:
  /// **'Documents: {documents} · Attachments: {attachments} · Metadata: {metadata} · Trash: {trash}'**
  String restoreBackupPreview(
    int documents,
    int attachments,
    int metadata,
    int trash,
  );

  /// No description provided for @previousStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'Previous data found'**
  String get previousStorageTitle;

  /// No description provided for @previousStorageBody.
  ///
  /// In en, this message translates to:
  /// **'SGI found data saved by an earlier installation on this device. Keep it to continue where you left off, or delete it and start fresh.'**
  String get previousStorageBody;

  /// No description provided for @previousStorageKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep my data'**
  String get previousStorageKeep;

  /// No description provided for @previousStorageDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete previous data'**
  String get previousStorageDelete;

  /// No description provided for @previousStorageDeleteWarning.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes all previous tasks, projects, notes, settings, attachments and automatic backups. This action cannot be undone.'**
  String get previousStorageDeleteWarning;

  /// No description provided for @noteNoAttachments.
  ///
  /// In en, this message translates to:
  /// **'This note has no attachments yet.'**
  String get noteNoAttachments;

  /// No description provided for @officialNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Official notifications'**
  String get officialNotificationsTitle;

  /// No description provided for @officialNotificationsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No announcements'**
  String get officialNotificationsEmptyTitle;

  /// No description provided for @officialNotificationsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Official announcements from the developer will appear here.'**
  String get officialNotificationsEmptyMessage;

  /// No description provided for @officialNotificationUnread.
  ///
  /// In en, this message translates to:
  /// **'{count} unread'**
  String officialNotificationUnread(int count);

  /// No description provided for @officialNotificationsDeveloperTitle.
  ///
  /// In en, this message translates to:
  /// **'Developer announcements'**
  String get officialNotificationsDeveloperTitle;

  /// No description provided for @officialNotificationsFeedTitle.
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get officialNotificationsFeedTitle;

  /// No description provided for @officialNotificationsFeedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'News and notices published by the developer.'**
  String get officialNotificationsFeedSubtitle;

  /// No description provided for @officialNotificationsLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest update'**
  String get officialNotificationsLatest;

  /// No description provided for @officialNotificationsFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get officialNotificationsFilterAll;

  /// No description provided for @officialNotificationsFilterUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get officialNotificationsFilterUnread;

  /// No description provided for @officialNotificationsUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You\'re all caught up.'**
  String get officialNotificationsUpToDate;

  /// No description provided for @officialNotificationsUnreadHint.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You have 1 unread announcement. Open it to read it.} other{You have {count} unread announcements. Open one to read it.}}'**
  String officialNotificationsUnreadHint(int count);

  /// No description provided for @officialNotificationsUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Updated {date}'**
  String officialNotificationsUpdatedAt(String date);

  /// No description provided for @officialNotificationsOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline: showing the last saved announcements.'**
  String get officialNotificationsOffline;

  /// No description provided for @officialNotificationsOpenLink.
  ///
  /// In en, this message translates to:
  /// **'Open link'**
  String get officialNotificationsOpenLink;

  /// No description provided for @officialNotificationsUpdateAction.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get officialNotificationsUpdateAction;

  /// No description provided for @officialNotificationsTypeUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get officialNotificationsTypeUpdate;

  /// No description provided for @officialNotificationsRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh announcements'**
  String get officialNotificationsRefresh;

  /// No description provided for @officialNotificationsNoUnreadTitle.
  ///
  /// In en, this message translates to:
  /// **'No unread announcements'**
  String get officialNotificationsNoUnreadTitle;

  /// No description provided for @officialNotificationsNoUnreadMessage.
  ///
  /// In en, this message translates to:
  /// **'New announcements will appear here.'**
  String get officialNotificationsNoUnreadMessage;

  /// No description provided for @officialNotificationsMarkedRead.
  ///
  /// In en, this message translates to:
  /// **'Announcements marked as read'**
  String get officialNotificationsMarkedRead;

  /// No description provided for @markAllAsRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all as read'**
  String get markAllAsRead;

  /// No description provided for @widgetsFinanceSection.
  ///
  /// In en, this message translates to:
  /// **'FINANCE'**
  String get widgetsFinanceSection;

  /// No description provided for @widgetsCalendarSection.
  ///
  /// In en, this message translates to:
  /// **'CALENDAR'**
  String get widgetsCalendarSection;

  /// No description provided for @financeBalance.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get financeBalance;

  /// No description provided for @financePatrimony.
  ///
  /// In en, this message translates to:
  /// **'Net worth'**
  String get financePatrimony;

  /// No description provided for @financePatrimonyTotal.
  ///
  /// In en, this message translates to:
  /// **'Declared net worth'**
  String get financePatrimonyTotal;

  /// No description provided for @financePatrimonyAdd.
  ///
  /// In en, this message translates to:
  /// **'Add holding'**
  String get financePatrimonyAdd;

  /// No description provided for @financePatrimonyEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit holding'**
  String get financePatrimonyEdit;

  /// No description provided for @financePatrimonyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No holdings yet'**
  String get financePatrimonyEmpty;

  /// No description provided for @financePatrimonyEmptyMsg.
  ///
  /// In en, this message translates to:
  /// **'Record where and how you keep your money to see your total.'**
  String get financePatrimonyEmptyMsg;

  /// No description provided for @financePatrimonyName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get financePatrimonyName;

  /// No description provided for @financePatrimonyNameHint.
  ///
  /// In en, this message translates to:
  /// **'Current account, fund, flat...'**
  String get financePatrimonyNameHint;

  /// No description provided for @financePatrimonyKind.
  ///
  /// In en, this message translates to:
  /// **'How do you hold it?'**
  String get financePatrimonyKind;

  /// No description provided for @financePatrimonyPlace.
  ///
  /// In en, this message translates to:
  /// **'Where?'**
  String get financePatrimonyPlace;

  /// No description provided for @financePatrimonyPlaceHint.
  ///
  /// In en, this message translates to:
  /// **'Bank, broker, home safe...'**
  String get financePatrimonyPlaceHint;

  /// No description provided for @financePatrimonyDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete holding?'**
  String get financePatrimonyDeleteTitle;

  /// No description provided for @financePatrimonyDeleteMsg.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" will be removed from your net worth.'**
  String financePatrimonyDeleteMsg(String name);

  /// No description provided for @financePatrimonyDeleted.
  ///
  /// In en, this message translates to:
  /// **'Holding deleted'**
  String get financePatrimonyDeleted;

  /// No description provided for @financePatrimonySaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save the holding'**
  String get financePatrimonySaveError;

  /// No description provided for @financePatrimonyDeleteError.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the holding'**
  String get financePatrimonyDeleteError;

  /// No description provided for @financePatrimonySince.
  ///
  /// In en, this message translates to:
  /// **'Since {date}'**
  String financePatrimonySince(String date);

  /// No description provided for @financePatrimonyValuedOn.
  ///
  /// In en, this message translates to:
  /// **'Valued on {date}'**
  String financePatrimonyValuedOn(String date);

  /// No description provided for @financePatrimonyValueNow.
  ///
  /// In en, this message translates to:
  /// **'Value now'**
  String get financePatrimonyValueNow;

  /// No description provided for @financePatrimonyHistory.
  ///
  /// In en, this message translates to:
  /// **'Net worth evolution'**
  String get financePatrimonyHistory;

  /// No description provided for @financePatrimonyHistoryHint.
  ///
  /// In en, this message translates to:
  /// **'Estimated from your holdings and recorded movements.'**
  String get financePatrimonyHistoryHint;

  /// No description provided for @financePatrimonyByKind.
  ///
  /// In en, this message translates to:
  /// **'Where it is'**
  String get financePatrimonyByKind;

  /// No description provided for @financePatrimonyByCategory.
  ///
  /// In en, this message translates to:
  /// **'What moved it'**
  String get financePatrimonyByCategory;

  /// No description provided for @financePatrimonyHoldings.
  ///
  /// In en, this message translates to:
  /// **'Holdings'**
  String get financePatrimonyHoldings;

  /// No description provided for @financePatrimonyNetChange.
  ///
  /// In en, this message translates to:
  /// **'Net change'**
  String get financePatrimonyNetChange;

  /// No description provided for @financePatrimonyDateUpdated.
  ///
  /// In en, this message translates to:
  /// **'Valuation date updated'**
  String get financePatrimonyDateUpdated;

  /// No description provided for @financeAssetKindCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get financeAssetKindCash;

  /// No description provided for @financeAssetKindBank.
  ///
  /// In en, this message translates to:
  /// **'Bank account'**
  String get financeAssetKindBank;

  /// No description provided for @financeAssetKindInvestment.
  ///
  /// In en, this message translates to:
  /// **'Investments'**
  String get financeAssetKindInvestment;

  /// No description provided for @financeAssetKindProperty.
  ///
  /// In en, this message translates to:
  /// **'Property'**
  String get financeAssetKindProperty;

  /// No description provided for @financeAssetKindOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get financeAssetKindOther;

  /// No description provided for @financeChartOthers.
  ///
  /// In en, this message translates to:
  /// **'Others'**
  String get financeChartOthers;

  /// No description provided for @statsModules.
  ///
  /// In en, this message translates to:
  /// **'Modules'**
  String get statsModules;

  /// No description provided for @statsWeeklyActivity.
  ///
  /// In en, this message translates to:
  /// **'Weekly activity'**
  String get statsWeeklyActivity;

  /// No description provided for @statsCreated.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get statsCreated;

  /// No description provided for @statsCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get statsCompleted;

  /// No description provided for @statsAverageRating.
  ///
  /// In en, this message translates to:
  /// **'Average rating'**
  String get statsAverageRating;

  /// No description provided for @statsPagesRead.
  ///
  /// In en, this message translates to:
  /// **'Pages read'**
  String get statsPagesRead;

  /// No description provided for @statsDestinations.
  ///
  /// In en, this message translates to:
  /// **'Destinations'**
  String get statsDestinations;

  /// No description provided for @statsDaysTravelled.
  ///
  /// In en, this message translates to:
  /// **'Days travelled'**
  String get statsDaysTravelled;

  /// No description provided for @statsTopGenres.
  ///
  /// In en, this message translates to:
  /// **'Top genres'**
  String get statsTopGenres;

  /// No description provided for @statsCurrentlyReading.
  ///
  /// In en, this message translates to:
  /// **'Currently reading'**
  String get statsCurrentlyReading;

  /// No description provided for @statsUpcomingTrips.
  ///
  /// In en, this message translates to:
  /// **'Upcoming trips'**
  String get statsUpcomingTrips;

  /// No description provided for @statsGoalHorizons.
  ///
  /// In en, this message translates to:
  /// **'Goals by horizon'**
  String get statsGoalHorizons;

  /// No description provided for @statsFinanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Finance statistics'**
  String get statsFinanceTitle;

  /// No description provided for @statsFinanceIncomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Income statistics'**
  String get statsFinanceIncomeTitle;

  /// No description provided for @statsFinanceExpenseTitle.
  ///
  /// In en, this message translates to:
  /// **'Expense statistics'**
  String get statsFinanceExpenseTitle;

  /// No description provided for @statsFinanceSavingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Savings statistics'**
  String get statsFinanceSavingsTitle;

  /// No description provided for @statsFinanceMonthlyAverage.
  ///
  /// In en, this message translates to:
  /// **'Monthly average'**
  String get statsFinanceMonthlyAverage;

  /// No description provided for @statsFinanceBestMonth.
  ///
  /// In en, this message translates to:
  /// **'Best month'**
  String get statsFinanceBestMonth;

  /// No description provided for @statsFinanceSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get statsFinanceSources;

  /// No description provided for @statsFinancePositiveMonths.
  ///
  /// In en, this message translates to:
  /// **'Positive months'**
  String get statsFinancePositiveMonths;

  /// No description provided for @financeIncomeByCategory.
  ///
  /// In en, this message translates to:
  /// **'Income by category'**
  String get financeIncomeByCategory;

  /// No description provided for @statsMediaTitle.
  ///
  /// In en, this message translates to:
  /// **'Movies and series statistics'**
  String get statsMediaTitle;

  /// No description provided for @statsBooksTitle.
  ///
  /// In en, this message translates to:
  /// **'Reading statistics'**
  String get statsBooksTitle;

  /// No description provided for @statsTripsTitle.
  ///
  /// In en, this message translates to:
  /// **'Travel statistics'**
  String get statsTripsTitle;

  /// No description provided for @searchBooksHint.
  ///
  /// In en, this message translates to:
  /// **'Search books or authors...'**
  String get searchBooksHint;

  /// No description provided for @searchTripsHint.
  ///
  /// In en, this message translates to:
  /// **'Search trips or destinations...'**
  String get searchTripsHint;

  /// No description provided for @searchMedicationsHint.
  ///
  /// In en, this message translates to:
  /// **'Search medications or notes...'**
  String get searchMedicationsHint;

  /// No description provided for @searchGymHint.
  ///
  /// In en, this message translates to:
  /// **'Search workouts or exercises...'**
  String get searchGymHint;

  /// No description provided for @quickTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get quickTitleLabel;

  /// No description provided for @settingsAppearanceReset.
  ///
  /// In en, this message translates to:
  /// **'Reset appearance'**
  String get settingsAppearanceReset;

  /// No description provided for @settingsAppearanceResetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Back to the default theme, color and typography'**
  String get settingsAppearanceResetSubtitle;

  /// No description provided for @settingsAppearanceResetDone.
  ///
  /// In en, this message translates to:
  /// **'Appearance reset'**
  String get settingsAppearanceResetDone;

  /// No description provided for @settingsAppearanceResetConfirm.
  ///
  /// In en, this message translates to:
  /// **'Theme, accent color, typography and visual effects will return to their defaults. Your data and layout are kept.'**
  String get settingsAppearanceResetConfirm;

  /// No description provided for @notificationBodyOnlyHint.
  ///
  /// In en, this message translates to:
  /// **'Only the body of notifications can be customized. Titles use the app language and are generated automatically.'**
  String get notificationBodyOnlyHint;

  /// No description provided for @navParking.
  ///
  /// In en, this message translates to:
  /// **'Parking'**
  String get navParking;

  /// No description provided for @navMedications.
  ///
  /// In en, this message translates to:
  /// **'Medications'**
  String get navMedications;

  /// No description provided for @navGym.
  ///
  /// In en, this message translates to:
  /// **'Gym'**
  String get navGym;

  /// No description provided for @medicationAdd.
  ///
  /// In en, this message translates to:
  /// **'Log intake'**
  String get medicationAdd;

  /// No description provided for @medicationsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Log the first intake of the day: what you took and when.'**
  String get medicationsEmptyMessage;

  /// No description provided for @medicationNoEntries.
  ///
  /// In en, this message translates to:
  /// **'No intakes this day'**
  String get medicationNoEntries;

  /// No description provided for @medicationToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get medicationToday;

  /// No description provided for @medicationDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get medicationDate;

  /// No description provided for @medicationTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get medicationTime;

  /// No description provided for @medicationMethod.
  ///
  /// In en, this message translates to:
  /// **'How it was taken'**
  String get medicationMethod;

  /// No description provided for @medicationMethodOral.
  ///
  /// In en, this message translates to:
  /// **'Oral'**
  String get medicationMethodOral;

  /// No description provided for @medicationMethodInjection.
  ///
  /// In en, this message translates to:
  /// **'Injection'**
  String get medicationMethodInjection;

  /// No description provided for @medicationMethodTopical.
  ///
  /// In en, this message translates to:
  /// **'Topical'**
  String get medicationMethodTopical;

  /// No description provided for @medicationMethodInhaled.
  ///
  /// In en, this message translates to:
  /// **'Inhaled'**
  String get medicationMethodInhaled;

  /// No description provided for @medicationMethodOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get medicationMethodOther;

  /// No description provided for @medicationDose.
  ///
  /// In en, this message translates to:
  /// **'Dose'**
  String get medicationDose;

  /// No description provided for @medicationsIntakesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} intakes'**
  String medicationsIntakesCount(int count);

  /// No description provided for @medicationTypeMedication.
  ///
  /// In en, this message translates to:
  /// **'Medication'**
  String get medicationTypeMedication;

  /// No description provided for @medicationTypeSupplement.
  ///
  /// In en, this message translates to:
  /// **'Supplement'**
  String get medicationTypeSupplement;

  /// No description provided for @medicationTypeOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get medicationTypeOther;

  /// No description provided for @medicationsDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete medication'**
  String get medicationsDeleteTitle;

  /// No description provided for @medicationsDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String medicationsDeleteMessage(String name);

  /// No description provided for @medicationsDeleted.
  ///
  /// In en, this message translates to:
  /// **'Medication deleted'**
  String get medicationsDeleted;

  /// No description provided for @medicationName.
  ///
  /// In en, this message translates to:
  /// **'Medication or supplement'**
  String get medicationName;

  /// No description provided for @medicationLog.
  ///
  /// In en, this message translates to:
  /// **'Log'**
  String get medicationLog;

  /// No description provided for @medicationPlans.
  ///
  /// In en, this message translates to:
  /// **'Plans'**
  String get medicationPlans;

  /// No description provided for @medicationPlanAdd.
  ///
  /// In en, this message translates to:
  /// **'New plan'**
  String get medicationPlanAdd;

  /// No description provided for @medicationPlanEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No plans yet'**
  String get medicationPlanEmptyTitle;

  /// No description provided for @medicationPlanEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Create a plan to see today\'s pending doses and check them off with one tap.'**
  String get medicationPlanEmptyMessage;

  /// No description provided for @medicationPlanTimes.
  ///
  /// In en, this message translates to:
  /// **'Doses'**
  String get medicationPlanTimes;

  /// No description provided for @medicationAddTime.
  ///
  /// In en, this message translates to:
  /// **'Add time'**
  String get medicationAddTime;

  /// No description provided for @medicationPlanNoTimes.
  ///
  /// In en, this message translates to:
  /// **'Add at least one time'**
  String get medicationPlanNoTimes;

  /// No description provided for @medicationPlanWeekdays.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get medicationPlanWeekdays;

  /// No description provided for @medicationPlanActive.
  ///
  /// In en, this message translates to:
  /// **'Plan active'**
  String get medicationPlanActive;

  /// No description provided for @medicationPlanInactive.
  ///
  /// In en, this message translates to:
  /// **'Plan paused'**
  String get medicationPlanInactive;

  /// No description provided for @medicationScheduledDoses.
  ///
  /// In en, this message translates to:
  /// **'Scheduled doses'**
  String get medicationScheduledDoses;

  /// No description provided for @medicationQuickTake.
  ///
  /// In en, this message translates to:
  /// **'Quick log'**
  String get medicationQuickTake;

  /// No description provided for @medicationEveryDay.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get medicationEveryDay;

  /// No description provided for @medicationDeletePlanTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete plan'**
  String get medicationDeletePlanTitle;

  /// No description provided for @medicationDeletePlanMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete the plan for \"{name}\"?'**
  String medicationDeletePlanMessage(String name);

  /// No description provided for @gymAdd.
  ///
  /// In en, this message translates to:
  /// **'New workout'**
  String get gymAdd;

  /// No description provided for @gymTraining.
  ///
  /// In en, this message translates to:
  /// **'Workouts'**
  String get gymTraining;

  /// No description provided for @gymProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get gymProgress;

  /// No description provided for @gymEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No workouts yet'**
  String get gymEmptyTitle;

  /// No description provided for @gymEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Record your first workout and start tracking your training.'**
  String get gymEmptyMessage;

  /// No description provided for @gymMinutes.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get gymMinutes;

  /// No description provided for @gymSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get gymSessionTitle;

  /// No description provided for @gymAllActivities.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get gymAllActivities;

  /// No description provided for @gymIntensity.
  ///
  /// In en, this message translates to:
  /// **'Intensity'**
  String get gymIntensity;

  /// No description provided for @gymExercises.
  ///
  /// In en, this message translates to:
  /// **'Exercises'**
  String get gymExercises;

  /// No description provided for @gymExerciseName.
  ///
  /// In en, this message translates to:
  /// **'Exercise'**
  String get gymExerciseName;

  /// No description provided for @gymSets.
  ///
  /// In en, this message translates to:
  /// **'Sets'**
  String get gymSets;

  /// No description provided for @gymReps.
  ///
  /// In en, this message translates to:
  /// **'Reps'**
  String get gymReps;

  /// No description provided for @gymWeightKg.
  ///
  /// In en, this message translates to:
  /// **'Weight (kg)'**
  String get gymWeightKg;

  /// No description provided for @gymAddExercise.
  ///
  /// In en, this message translates to:
  /// **'Add exercise'**
  String get gymAddExercise;

  /// No description provided for @gymVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get gymVolume;

  /// No description provided for @gymStreak.
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get gymStreak;

  /// No description provided for @gymTotalSessions.
  ///
  /// In en, this message translates to:
  /// **'Total sessions'**
  String get gymTotalSessions;

  /// No description provided for @gymTotalMinutes.
  ///
  /// In en, this message translates to:
  /// **'Total minutes'**
  String get gymTotalMinutes;

  /// No description provided for @gymTopExercises.
  ///
  /// In en, this message translates to:
  /// **'Top exercises by volume'**
  String get gymTopExercises;

  /// No description provided for @gymLast7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get gymLast7Days;

  /// No description provided for @gymNoExercises.
  ///
  /// In en, this message translates to:
  /// **'No exercises recorded'**
  String get gymNoExercises;

  /// No description provided for @gymRepeatLast.
  ///
  /// In en, this message translates to:
  /// **'Repeat last'**
  String get gymRepeatLast;

  /// No description provided for @gymRecentExercises.
  ///
  /// In en, this message translates to:
  /// **'Recent exercises'**
  String get gymRecentExercises;

  /// No description provided for @gymPersonalRecords.
  ///
  /// In en, this message translates to:
  /// **'Personal records'**
  String get gymPersonalRecords;

  /// No description provided for @gymNoRecords.
  ///
  /// In en, this message translates to:
  /// **'No weighted exercises recorded yet'**
  String get gymNoRecords;

  /// No description provided for @gymActivityStrength.
  ///
  /// In en, this message translates to:
  /// **'Strength'**
  String get gymActivityStrength;

  /// No description provided for @gymActivityCardio.
  ///
  /// In en, this message translates to:
  /// **'Cardio'**
  String get gymActivityCardio;

  /// No description provided for @gymActivityMobility.
  ///
  /// In en, this message translates to:
  /// **'Mobility'**
  String get gymActivityMobility;

  /// No description provided for @gymActivityOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get gymActivityOther;

  /// No description provided for @gymDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration (minutes)'**
  String get gymDuration;

  /// No description provided for @gymDurationInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid duration'**
  String get gymDurationInvalid;

  /// No description provided for @gymDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get gymDate;

  /// No description provided for @gymDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete session'**
  String get gymDeleteTitle;

  /// No description provided for @gymDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String gymDeleteMessage(String name);

  /// No description provided for @gymDeleted.
  ///
  /// In en, this message translates to:
  /// **'Session deleted'**
  String get gymDeleted;

  /// No description provided for @collectionHeaderHide.
  ///
  /// In en, this message translates to:
  /// **'Hide header'**
  String get collectionHeaderHide;

  /// No description provided for @collectionHeaderShow.
  ///
  /// In en, this message translates to:
  /// **'Show header'**
  String get collectionHeaderShow;

  /// No description provided for @agendaWeek.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get agendaWeek;

  /// No description provided for @agendaDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get agendaDay;

  /// No description provided for @agendaMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get agendaMonth;

  /// No description provided for @previousWeek.
  ///
  /// In en, this message translates to:
  /// **'Previous week'**
  String get previousWeek;

  /// No description provided for @nextWeek.
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get nextWeek;

  /// No description provided for @filterPriority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get filterPriority;

  /// No description provided for @filterDueDate.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get filterDueDate;

  /// No description provided for @selectDateRange.
  ///
  /// In en, this message translates to:
  /// **'Select dates'**
  String get selectDateRange;

  /// No description provided for @loadingTasks.
  ///
  /// In en, this message translates to:
  /// **'Loading priority tasks'**
  String get loadingTasks;

  /// No description provided for @loadingProjects.
  ///
  /// In en, this message translates to:
  /// **'Rebuilding projects'**
  String get loadingProjects;

  /// No description provided for @loadingSession.
  ///
  /// In en, this message translates to:
  /// **'Preparing your data'**
  String get loadingSession;

  /// No description provided for @almostReady.
  ///
  /// In en, this message translates to:
  /// **'Almost done'**
  String get almostReady;

  /// No description provided for @defaultTagResearch.
  ///
  /// In en, this message translates to:
  /// **'🔍 Research'**
  String get defaultTagResearch;

  /// No description provided for @defaultTagPersonal.
  ///
  /// In en, this message translates to:
  /// **'🏠 Personal'**
  String get defaultTagPersonal;

  /// No description provided for @defaultTagIdeas.
  ///
  /// In en, this message translates to:
  /// **'💡 Ideas'**
  String get defaultTagIdeas;

  /// No description provided for @defaultTagImportant.
  ///
  /// In en, this message translates to:
  /// **'⭐ Important'**
  String get defaultTagImportant;

  /// No description provided for @defaultTagUrgent.
  ///
  /// In en, this message translates to:
  /// **'🔥 Urgent'**
  String get defaultTagUrgent;

  /// No description provided for @defaultTagBlocked.
  ///
  /// In en, this message translates to:
  /// **'🚫 Blocked'**
  String get defaultTagBlocked;

  /// No description provided for @defaultTagInProgress.
  ///
  /// In en, this message translates to:
  /// **'⚙️ In progress'**
  String get defaultTagInProgress;

  /// No description provided for @defaultTagReview.
  ///
  /// In en, this message translates to:
  /// **'👁️ Review'**
  String get defaultTagReview;

  /// No description provided for @defaultTagActive.
  ///
  /// In en, this message translates to:
  /// **'✅ Active'**
  String get defaultTagActive;

  /// No description provided for @defaultTagOnHold.
  ///
  /// In en, this message translates to:
  /// **'⏸️ On hold'**
  String get defaultTagOnHold;

  /// No description provided for @defaultTagCompleted.
  ///
  /// In en, this message translates to:
  /// **'🎉 Completed'**
  String get defaultTagCompleted;

  /// No description provided for @defaultTagArchived.
  ///
  /// In en, this message translates to:
  /// **'📦 Archived'**
  String get defaultTagArchived;

  /// No description provided for @defaultTagShortTerm.
  ///
  /// In en, this message translates to:
  /// **'🎯 Short term'**
  String get defaultTagShortTerm;

  /// No description provided for @defaultTagLongTerm.
  ///
  /// In en, this message translates to:
  /// **'🏔️ Long term'**
  String get defaultTagLongTerm;

  /// No description provided for @defaultTagHealth.
  ///
  /// In en, this message translates to:
  /// **'💪 Health'**
  String get defaultTagHealth;

  /// No description provided for @defaultTagLearning.
  ///
  /// In en, this message translates to:
  /// **'📚 Learning'**
  String get defaultTagLearning;

  /// No description provided for @defaultCategorySalary.
  ///
  /// In en, this message translates to:
  /// **'Salary'**
  String get defaultCategorySalary;

  /// No description provided for @defaultCategoryFreelance.
  ///
  /// In en, this message translates to:
  /// **'Freelance'**
  String get defaultCategoryFreelance;

  /// No description provided for @defaultCategoryInvestment.
  ///
  /// In en, this message translates to:
  /// **'Investment'**
  String get defaultCategoryInvestment;

  /// No description provided for @defaultCategoryOtherIncome.
  ///
  /// In en, this message translates to:
  /// **'Other income'**
  String get defaultCategoryOtherIncome;

  /// No description provided for @defaultCategoryFood.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get defaultCategoryFood;

  /// No description provided for @defaultCategoryTransport.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get defaultCategoryTransport;

  /// No description provided for @defaultCategoryHousing.
  ///
  /// In en, this message translates to:
  /// **'Housing'**
  String get defaultCategoryHousing;

  /// No description provided for @defaultCategoryUtilities.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get defaultCategoryUtilities;

  /// No description provided for @defaultCategoryEntertainment.
  ///
  /// In en, this message translates to:
  /// **'Entertainment'**
  String get defaultCategoryEntertainment;

  /// No description provided for @defaultCategoryHealth.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get defaultCategoryHealth;

  /// No description provided for @defaultCategoryEducation.
  ///
  /// In en, this message translates to:
  /// **'Education'**
  String get defaultCategoryEducation;

  /// No description provided for @defaultCategoryShopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get defaultCategoryShopping;

  /// No description provided for @defaultCategoryInsurance.
  ///
  /// In en, this message translates to:
  /// **'Insurance'**
  String get defaultCategoryInsurance;

  /// No description provided for @defaultCategoryMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get defaultCategoryMaintenance;

  /// No description provided for @defaultCategoryOtherExpense.
  ///
  /// In en, this message translates to:
  /// **'Other expense'**
  String get defaultCategoryOtherExpense;

  /// No description provided for @financeOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get financeOverview;

  /// No description provided for @financeMovements.
  ///
  /// In en, this message translates to:
  /// **'Movements'**
  String get financeMovements;

  /// No description provided for @financeBudget.
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get financeBudget;

  /// No description provided for @financeAnalytics.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get financeAnalytics;

  /// No description provided for @financeBackToSgi.
  ///
  /// In en, this message translates to:
  /// **'Back to SGI'**
  String get financeBackToSgi;

  /// No description provided for @financeMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get financeMore;

  /// No description provided for @financeCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get financeCategories;

  /// No description provided for @financeRegionalSettings.
  ///
  /// In en, this message translates to:
  /// **'Regional settings'**
  String get financeRegionalSettings;

  /// No description provided for @financeListFilters.
  ///
  /// In en, this message translates to:
  /// **'List filters'**
  String get financeListFilters;

  /// No description provided for @financePeriod.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get financePeriod;

  /// No description provided for @financeExportScopeTitle.
  ///
  /// In en, this message translates to:
  /// **'Export transactions'**
  String get financeExportScopeTitle;

  /// No description provided for @financeExportScopeHint.
  ///
  /// In en, this message translates to:
  /// **'Choose what to include before generating the file.'**
  String get financeExportScopeHint;

  /// No description provided for @financeExportScopePeriod.
  ///
  /// In en, this message translates to:
  /// **'Full period ({period})'**
  String financeExportScopePeriod(String period);

  /// No description provided for @financeExportScopeFiltered.
  ///
  /// In en, this message translates to:
  /// **'Filtered result ({count})'**
  String financeExportScopeFiltered(int count);

  /// No description provided for @financeExportScopeSelection.
  ///
  /// In en, this message translates to:
  /// **'Selection ({count})'**
  String financeExportScopeSelection(int count);

  /// No description provided for @financeExportScopeAll.
  ///
  /// In en, this message translates to:
  /// **'All transactions ({count})'**
  String financeExportScopeAll(int count);

  /// No description provided for @financeDateRangeInvalid.
  ///
  /// In en, this message translates to:
  /// **'The start date must be on or before the end date.'**
  String get financeDateRangeInvalid;

  /// No description provided for @financeNoComparableData.
  ///
  /// In en, this message translates to:
  /// **'No comparable data'**
  String get financeNoComparableData;

  /// No description provided for @financeSavingsRateLabel.
  ///
  /// In en, this message translates to:
  /// **'Savings rate'**
  String get financeSavingsRateLabel;

  /// No description provided for @financeSpent.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get financeSpent;

  /// No description provided for @financeRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get financeRemaining;

  /// No description provided for @financeExcess.
  ///
  /// In en, this message translates to:
  /// **'Excess'**
  String get financeExcess;

  /// No description provided for @financeWithinLimit.
  ///
  /// In en, this message translates to:
  /// **'Within limit'**
  String get financeWithinLimit;

  /// No description provided for @financeConsumedPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}% used'**
  String financeConsumedPercent(int percent);

  /// No description provided for @financeHighestSpending.
  ///
  /// In en, this message translates to:
  /// **'Highest spending'**
  String get financeHighestSpending;

  /// No description provided for @financeHighestExcess.
  ///
  /// In en, this message translates to:
  /// **'Highest excess'**
  String get financeHighestExcess;

  /// No description provided for @financePatrimonyEstimated.
  ///
  /// In en, this message translates to:
  /// **'Estimated net worth'**
  String get financePatrimonyEstimated;

  /// No description provided for @financePatrimonyEstimatedHint.
  ///
  /// In en, this message translates to:
  /// **'Declared holdings plus the net flow of transactions after the valuation date.'**
  String get financePatrimonyEstimatedHint;

  /// No description provided for @financeEstimated.
  ///
  /// In en, this message translates to:
  /// **'Estimated'**
  String get financeEstimated;

  /// No description provided for @financeOverviewEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Start tracking your finances'**
  String get financeOverviewEmptyTitle;

  /// No description provided for @financeOverviewEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Add your first transaction to see income, expenses and balance.'**
  String get financeOverviewEmptyMessage;

  /// No description provided for @financeAddFirstTransaction.
  ///
  /// In en, this message translates to:
  /// **'Add first transaction'**
  String get financeAddFirstTransaction;

  /// No description provided for @financeActiveRule.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get financeActiveRule;

  /// No description provided for @financePausedRule.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get financePausedRule;

  /// No description provided for @financeFinishedRule.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get financeFinishedRule;

  /// No description provided for @financeTagsEditorLabel.
  ///
  /// In en, this message translates to:
  /// **'Tags (comma separated)'**
  String get financeTagsEditorLabel;

  /// No description provided for @financeTagsHint.
  ///
  /// In en, this message translates to:
  /// **'Separate tags with commas'**
  String get financeTagsHint;

  /// No description provided for @financeAverageOverActiveMonths.
  ///
  /// In en, this message translates to:
  /// **'Average over {count} active months'**
  String financeAverageOverActiveMonths(int count);

  /// No description provided for @financeComparedToPrevious.
  ///
  /// In en, this message translates to:
  /// **'vs. {period}'**
  String financeComparedToPrevious(String period);

  /// No description provided for @financeViewData.
  ///
  /// In en, this message translates to:
  /// **'View data'**
  String get financeViewData;

  /// No description provided for @financeHideData.
  ///
  /// In en, this message translates to:
  /// **'Hide data'**
  String get financeHideData;

  /// No description provided for @financeResolveCategory.
  ///
  /// In en, this message translates to:
  /// **'Resolve'**
  String get financeResolveCategory;

  /// No description provided for @financeUnresolvedCategories.
  ///
  /// In en, this message translates to:
  /// **'Unresolved legacy categories'**
  String get financeUnresolvedCategories;

  /// No description provided for @financeUnresolvedCategoriesHint.
  ///
  /// In en, this message translates to:
  /// **'These references could not be matched safely. Choose a category for each one.'**
  String get financeUnresolvedCategoriesHint;

  /// No description provided for @financeUnresolvedKindTransaction.
  ///
  /// In en, this message translates to:
  /// **'Transaction'**
  String get financeUnresolvedKindTransaction;

  /// No description provided for @financeUnresolvedKindRecurring.
  ///
  /// In en, this message translates to:
  /// **'Recurring'**
  String get financeUnresolvedKindRecurring;

  /// No description provided for @financeUnresolvedKindBudget.
  ///
  /// In en, this message translates to:
  /// **'Budget limit'**
  String get financeUnresolvedKindBudget;

  /// No description provided for @financeUnresolvedReasonMissing.
  ///
  /// In en, this message translates to:
  /// **'Category not found'**
  String get financeUnresolvedReasonMissing;

  /// No description provided for @financeUnresolvedReasonAmbiguous.
  ///
  /// In en, this message translates to:
  /// **'Multiple categories share that name'**
  String get financeUnresolvedReasonAmbiguous;

  /// No description provided for @financeCategoryIcon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get financeCategoryIcon;

  /// No description provided for @financeCategoryColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get financeCategoryColor;

  /// No description provided for @financeRecentActivity.
  ///
  /// In en, this message translates to:
  /// **'Recent activity'**
  String get financeRecentActivity;

  /// No description provided for @financeUpcomingRecurring.
  ///
  /// In en, this message translates to:
  /// **'Upcoming recurring'**
  String get financeUpcomingRecurring;

  /// No description provided for @financeEmptyPeriod.
  ///
  /// In en, this message translates to:
  /// **'No transactions in this period'**
  String get financeEmptyPeriod;

  /// No description provided for @financePeriodSummary.
  ///
  /// In en, this message translates to:
  /// **'Period summary'**
  String get financePeriodSummary;

  /// No description provided for @financeCashFlow.
  ///
  /// In en, this message translates to:
  /// **'Cash flow'**
  String get financeCashFlow;

  /// No description provided for @financeEditTags.
  ///
  /// In en, this message translates to:
  /// **'Edit tags'**
  String get financeEditTags;

  /// No description provided for @financeFilteredSummary.
  ///
  /// In en, this message translates to:
  /// **'Filtered result'**
  String get financeFilteredSummary;

  /// No description provided for @financeAllMovements.
  ///
  /// In en, this message translates to:
  /// **'All transactions'**
  String get financeAllMovements;

  /// No description provided for @financeClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get financeClearSearch;

  /// No description provided for @financeFavoriteHint.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get financeFavoriteHint;

  /// No description provided for @financeDuplicateTransaction.
  ///
  /// In en, this message translates to:
  /// **'Duplicate transaction'**
  String get financeDuplicateTransaction;

  /// No description provided for @statsFinanceRange.
  ///
  /// In en, this message translates to:
  /// **'Range'**
  String get statsFinanceRange;

  /// No description provided for @statsFinanceFullYear.
  ///
  /// In en, this message translates to:
  /// **'Full year'**
  String get statsFinanceFullYear;

  /// No description provided for @statsFinanceLast12Months.
  ///
  /// In en, this message translates to:
  /// **'Last 12 months'**
  String get statsFinanceLast12Months;

  /// No description provided for @statsFinanceLast12Title.
  ///
  /// In en, this message translates to:
  /// **'Last 12 months flow'**
  String get statsFinanceLast12Title;

  /// No description provided for @saveStatusUnchanged.
  ///
  /// In en, this message translates to:
  /// **'No changes'**
  String get saveStatusUnchanged;

  /// No description provided for @saveStatusError.
  ///
  /// In en, this message translates to:
  /// **'Save error'**
  String get saveStatusError;

  /// No description provided for @deadlineBeforeStartError.
  ///
  /// In en, this message translates to:
  /// **'The deadline cannot be earlier than the start date'**
  String get deadlineBeforeStartError;

  /// No description provided for @noAreas.
  ///
  /// In en, this message translates to:
  /// **'No areas'**
  String get noAreas;

  /// No description provided for @projectAreasHint.
  ///
  /// In en, this message translates to:
  /// **'Areas separated by commas'**
  String get projectAreasHint;

  /// No description provided for @notCompletedTasks.
  ///
  /// In en, this message translates to:
  /// **'Not completed'**
  String get notCompletedTasks;

  /// No description provided for @duplicateProjectTitle.
  ///
  /// In en, this message translates to:
  /// **'Duplicate project'**
  String get duplicateProjectTitle;

  /// No description provided for @duplicateProjectMessage.
  ///
  /// In en, this message translates to:
  /// **'Project details, tags, areas and linked goals will be copied. Tasks and notes will not be copied.'**
  String get duplicateProjectMessage;

  /// No description provided for @applyTemplateConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Apply template'**
  String get applyTemplateConfirmTitle;

  /// No description provided for @applyTemplateConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'The current title, description, objective, emoji and color will be replaced. Dates, status, priority, tasks, notes, goals, areas and tags will be kept; the template tag will be added.'**
  String get applyTemplateConfirmMessage;

  /// No description provided for @projectLinksSyncError.
  ///
  /// In en, this message translates to:
  /// **'The project was saved, but its links could not be synced. Try again.'**
  String get projectLinksSyncError;

  /// No description provided for @projectReassignWarning.
  ///
  /// In en, this message translates to:
  /// **'Tasks or notes from another project will be reassigned when you save.'**
  String get projectReassignWarning;

  /// No description provided for @reassignedFromProject.
  ///
  /// In en, this message translates to:
  /// **'Will move from “{project}”'**
  String reassignedFromProject(String project);

  /// No description provided for @sectionTipTitle.
  ///
  /// In en, this message translates to:
  /// **'Did you know...?'**
  String get sectionTipTitle;

  /// No description provided for @sectionTipDismiss.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get sectionTipDismiss;

  /// No description provided for @sectionTipAnother.
  ///
  /// In en, this message translates to:
  /// **'Another tip'**
  String get sectionTipAnother;

  /// No description provided for @tipDashboard.
  ///
  /// In en, this message translates to:
  /// **'Here is your day at a glance: today\'s tasks, your schedule and project progress.'**
  String get tipDashboard;

  /// No description provided for @tipDashboard2.
  ///
  /// In en, this message translates to:
  /// **'Reorder or hide dashboard sections in Settings > Home layout to keep only what you use.'**
  String get tipDashboard2;

  /// No description provided for @tipDashboard3.
  ///
  /// In en, this message translates to:
  /// **'Tap a module card in the overview to jump straight to that section.'**
  String get tipDashboard3;

  /// No description provided for @tipDashboard4.
  ///
  /// In en, this message translates to:
  /// **'The calendar widget shows the events and tasks for the selected day.'**
  String get tipDashboard4;

  /// No description provided for @tipDashboard5.
  ///
  /// In en, this message translates to:
  /// **'The timeline summarises upcoming items from several modules in one place.'**
  String get tipDashboard5;

  /// No description provided for @tipDashboard6.
  ///
  /// In en, this message translates to:
  /// **'The status donut chart breaks down your tasks at a glance.'**
  String get tipDashboard6;

  /// No description provided for @tipDashboard7.
  ///
  /// In en, this message translates to:
  /// **'The weekly activity bars help you spot your most productive days.'**
  String get tipDashboard7;

  /// No description provided for @tipDashboard8.
  ///
  /// In en, this message translates to:
  /// **'The heatmap shows how your activity is distributed over time.'**
  String get tipDashboard8;

  /// No description provided for @tipDashboard9.
  ///
  /// In en, this message translates to:
  /// **'The overdue card highlights the tasks that need attention first.'**
  String get tipDashboard9;

  /// No description provided for @tipDashboard10.
  ///
  /// In en, this message translates to:
  /// **'Recent notes gives you quick access to your latest ideas.'**
  String get tipDashboard10;

  /// No description provided for @tipDashboard11.
  ///
  /// In en, this message translates to:
  /// **'The sparkline tracks progress without opening each module.'**
  String get tipDashboard11;

  /// No description provided for @tipDashboard12.
  ///
  /// In en, this message translates to:
  /// **'Widgets in Settings > Widgets preview today\'s summary for tasks, finance and events.'**
  String get tipDashboard12;

  /// No description provided for @tipCalendar.
  ///
  /// In en, this message translates to:
  /// **'Tap any day to see its events and tasks. Public holidays follow the region chosen in Settings.'**
  String get tipCalendar;

  /// No description provided for @tipCalendar2.
  ///
  /// In en, this message translates to:
  /// **'Use the day, month and year views to zoom from one day to a whole year.'**
  String get tipCalendar2;

  /// No description provided for @tipCalendar3.
  ///
  /// In en, this message translates to:
  /// **'Add an event from the + button and choose its date, time or all-day mode.'**
  String get tipCalendar3;

  /// No description provided for @tipCalendar4.
  ///
  /// In en, this message translates to:
  /// **'Repeat an event daily, weekly, monthly or yearly with a recurrence rule.'**
  String get tipCalendar4;

  /// No description provided for @tipCalendar5.
  ///
  /// In en, this message translates to:
  /// **'Create custom event types with their own color, icon and notification sound.'**
  String get tipCalendar5;

  /// No description provided for @tipCalendar6.
  ///
  /// In en, this message translates to:
  /// **'Events can store a location and a link so you have the details when you need them.'**
  String get tipCalendar6;

  /// No description provided for @tipCalendar7.
  ///
  /// In en, this message translates to:
  /// **'Toggle all-day events to keep birthdays and trips at the top of the day.'**
  String get tipCalendar7;

  /// No description provided for @tipCalendar8.
  ///
  /// In en, this message translates to:
  /// **'Show or hide tasks and projects on the calendar from Settings > Language and region.'**
  String get tipCalendar8;

  /// No description provided for @tipCalendar9.
  ///
  /// In en, this message translates to:
  /// **'Holiday colors and regions are configurable in Settings > Language and region.'**
  String get tipCalendar9;

  /// No description provided for @tipCalendar10.
  ///
  /// In en, this message translates to:
  /// **'Tap an event to edit its times, reminders, notes or favourite state.'**
  String get tipCalendar10;

  /// No description provided for @tipCalendar11.
  ///
  /// In en, this message translates to:
  /// **'Reminders respect your notification preferences and quiet hours.'**
  String get tipCalendar11;

  /// No description provided for @tipCalendar12.
  ///
  /// In en, this message translates to:
  /// **'The time grid shows overlapping events side by side so nothing gets hidden.'**
  String get tipCalendar12;

  /// No description provided for @tipTasks.
  ///
  /// In en, this message translates to:
  /// **'Swipe a task or long-press it to select several. Use the + button to create tasks by typing in plain language.'**
  String get tipTasks;

  /// No description provided for @tipTasks2.
  ///
  /// In en, this message translates to:
  /// **'Quick capture understands phrases like \'Buy milk tomorrow at 18:00\' and fills the due date for you.'**
  String get tipTasks2;

  /// No description provided for @tipTasks3.
  ///
  /// In en, this message translates to:
  /// **'Break a task into subtasks to track progress step by step.'**
  String get tipTasks3;

  /// No description provided for @tipTasks4.
  ///
  /// In en, this message translates to:
  /// **'Set a recurrence to turn a task into a repeating habit.'**
  String get tipTasks4;

  /// No description provided for @tipTasks5.
  ///
  /// In en, this message translates to:
  /// **'Link tasks to notes, goals or a project to keep all the context together.'**
  String get tipTasks5;

  /// No description provided for @tipTasks6.
  ///
  /// In en, this message translates to:
  /// **'Filter by status, priority, tag or due date to focus on a large list.'**
  String get tipTasks6;

  /// No description provided for @tipTasks7.
  ///
  /// In en, this message translates to:
  /// **'Long-press to enter selection mode and complete, reschedule or delete several tasks at once.'**
  String get tipTasks7;

  /// No description provided for @tipTasks8.
  ///
  /// In en, this message translates to:
  /// **'Record estimated and actual hours to compare your planning with reality.'**
  String get tipTasks8;

  /// No description provided for @tipTasks9.
  ///
  /// In en, this message translates to:
  /// **'Add a reminder in minutes to get notified before the task is due.'**
  String get tipTasks9;

  /// No description provided for @tipTasks10.
  ///
  /// In en, this message translates to:
  /// **'Mark a task as a milestone to highlight key checkpoints.'**
  String get tipTasks10;

  /// No description provided for @tipTasks11.
  ///
  /// In en, this message translates to:
  /// **'Use search operators like tipo:tarea, estado:pendiente or etiqueta:work.'**
  String get tipTasks11;

  /// No description provided for @tipTasks12.
  ///
  /// In en, this message translates to:
  /// **'Change the default tasks view and sort order in Settings > Behavior.'**
  String get tipTasks12;

  /// No description provided for @tipProjects.
  ///
  /// In en, this message translates to:
  /// **'Switch between board and list views, filter by status, and long-press a project to select several at once.'**
  String get tipProjects;

  /// No description provided for @tipProjects2.
  ///
  /// In en, this message translates to:
  /// **'Start a project from a template to get tasks and notes organised from day one.'**
  String get tipProjects2;

  /// No description provided for @tipProjects3.
  ///
  /// In en, this message translates to:
  /// **'Group projects by areas and filter by status to focus on active work.'**
  String get tipProjects3;

  /// No description provided for @tipProjects4.
  ///
  /// In en, this message translates to:
  /// **'Set a deadline and the app warns you if it is earlier than the start date.'**
  String get tipProjects4;

  /// No description provided for @tipProjects5.
  ///
  /// In en, this message translates to:
  /// **'Link goals, tasks and notes to see progress and context in one place.'**
  String get tipProjects5;

  /// No description provided for @tipProjects6.
  ///
  /// In en, this message translates to:
  /// **'Use the board view to move projects through their statuses visually.'**
  String get tipProjects6;

  /// No description provided for @tipProjects7.
  ///
  /// In en, this message translates to:
  /// **'Use tags and colors to tell projects apart at a glance.'**
  String get tipProjects7;

  /// No description provided for @tipProjects8.
  ///
  /// In en, this message translates to:
  /// **'Long-press a project to select several and apply bulk actions.'**
  String get tipProjects8;

  /// No description provided for @tipProjects9.
  ///
  /// In en, this message translates to:
  /// **'Write an objective so the purpose of the project stays visible.'**
  String get tipProjects9;

  /// No description provided for @tipProjects10.
  ///
  /// In en, this message translates to:
  /// **'Project progress combines linked tasks and goals automatically.'**
  String get tipProjects10;

  /// No description provided for @tipProjects11.
  ///
  /// In en, this message translates to:
  /// **'Search projects by title, area, tag or status from the collection header.'**
  String get tipProjects11;

  /// No description provided for @tipProjects12.
  ///
  /// In en, this message translates to:
  /// **'Mark a project as completed when finished to keep your active list clean.'**
  String get tipProjects12;

  /// No description provided for @tipGoals.
  ///
  /// In en, this message translates to:
  /// **'Define goals with a time horizon and track their progress from each goal\'s detail screen.'**
  String get tipGoals;

  /// No description provided for @tipGoals2.
  ///
  /// In en, this message translates to:
  /// **'Track numeric goals with a current value and target to see exact progress.'**
  String get tipGoals2;

  /// No description provided for @tipGoals3.
  ///
  /// In en, this message translates to:
  /// **'Choose monthly, quarterly or yearly horizons to organise your plans.'**
  String get tipGoals3;

  /// No description provided for @tipGoals4.
  ///
  /// In en, this message translates to:
  /// **'Use board view to review goals by horizon at a glance.'**
  String get tipGoals4;

  /// No description provided for @tipGoals5.
  ///
  /// In en, this message translates to:
  /// **'Link projects to a goal to connect daily work with long-term objectives.'**
  String get tipGoals5;

  /// No description provided for @tipGoals6.
  ///
  /// In en, this message translates to:
  /// **'Customize the metric label to match what you measure: books, savings, kilometres...'**
  String get tipGoals6;

  /// No description provided for @tipGoals7.
  ///
  /// In en, this message translates to:
  /// **'Pick a color for each goal to spot it quickly in lists and cards.'**
  String get tipGoals7;

  /// No description provided for @tipGoals8.
  ///
  /// In en, this message translates to:
  /// **'Tap a goal to update its progress without leaving the detail screen.'**
  String get tipGoals8;

  /// No description provided for @tipGoals9.
  ///
  /// In en, this message translates to:
  /// **'Filter goals by status and search by title or description.'**
  String get tipGoals9;

  /// No description provided for @tipGoals10.
  ///
  /// In en, this message translates to:
  /// **'Add a description to record why the goal matters and how you will reach it.'**
  String get tipGoals10;

  /// No description provided for @tipGoals11.
  ///
  /// In en, this message translates to:
  /// **'Goals with linked projects update their progress as projects advance.'**
  String get tipGoals11;

  /// No description provided for @tipGoals12.
  ///
  /// In en, this message translates to:
  /// **'Review your goals weekly from the dashboard overview.'**
  String get tipGoals12;

  /// No description provided for @tipNotes.
  ///
  /// In en, this message translates to:
  /// **'Organize your notes into notebooks and use search to find them by content.'**
  String get tipNotes;

  /// No description provided for @tipNotes2.
  ///
  /// In en, this message translates to:
  /// **'Use the rich text editor to format headings, lists and quotes.'**
  String get tipNotes2;

  /// No description provided for @tipNotes3.
  ///
  /// In en, this message translates to:
  /// **'Create notebooks to separate work, personal and project notes.'**
  String get tipNotes3;

  /// No description provided for @tipNotes4.
  ///
  /// In en, this message translates to:
  /// **'Add tags to find related notes across notebooks.'**
  String get tipNotes4;

  /// No description provided for @tipNotes5.
  ///
  /// In en, this message translates to:
  /// **'Link notes to tasks, projects, goals or other notes to build your second brain.'**
  String get tipNotes5;

  /// No description provided for @tipNotes6.
  ///
  /// In en, this message translates to:
  /// **'Attach files and images to a note and open them from the note detail.'**
  String get tipNotes6;

  /// No description provided for @tipNotes7.
  ///
  /// In en, this message translates to:
  /// **'Notes save automatically while you write, so you never lose changes.'**
  String get tipNotes7;

  /// No description provided for @tipNotes8.
  ///
  /// In en, this message translates to:
  /// **'Choose a color and emoji for each note to make your list easier to scan.'**
  String get tipNotes8;

  /// No description provided for @tipNotes9.
  ///
  /// In en, this message translates to:
  /// **'Search inside note content, not just titles, with the global search.'**
  String get tipNotes9;

  /// No description provided for @tipNotes10.
  ///
  /// In en, this message translates to:
  /// **'Open a note\'s relations panel to see its links and backlinks.'**
  String get tipNotes10;

  /// No description provided for @tipNotes11.
  ///
  /// In en, this message translates to:
  /// **'Mark important notes as favourites to reach them faster.'**
  String get tipNotes11;

  /// No description provided for @tipNotes12.
  ///
  /// In en, this message translates to:
  /// **'Change the default notes view between list and grid in Settings > Behavior.'**
  String get tipNotes12;

  /// No description provided for @tipDiary.
  ///
  /// In en, this message translates to:
  /// **'Write one entry a day and pick a template to reflect faster.'**
  String get tipDiary;

  /// No description provided for @tipDiary2.
  ///
  /// In en, this message translates to:
  /// **'Pick a template to start writing without staring at a blank page.'**
  String get tipDiary2;

  /// No description provided for @tipDiary3.
  ///
  /// In en, this message translates to:
  /// **'Record your mood with each entry to see patterns over time.'**
  String get tipDiary3;

  /// No description provided for @tipDiary4.
  ///
  /// In en, this message translates to:
  /// **'Switch between week, month and year views to revisit memories.'**
  String get tipDiary4;

  /// No description provided for @tipDiary5.
  ///
  /// In en, this message translates to:
  /// **'Add photos to an entry to keep the moment with the story.'**
  String get tipDiary5;

  /// No description provided for @tipDiary6.
  ///
  /// In en, this message translates to:
  /// **'Link diary entries to notes, tasks, goals or projects.'**
  String get tipDiary6;

  /// No description provided for @tipDiary7.
  ///
  /// In en, this message translates to:
  /// **'The editor autosaves your entry while you write.'**
  String get tipDiary7;

  /// No description provided for @tipDiary8.
  ///
  /// In en, this message translates to:
  /// **'Use the diary search to find entries by title, mood or text.'**
  String get tipDiary8;

  /// No description provided for @tipDiary9.
  ///
  /// In en, this message translates to:
  /// **'Export your diary entries from Data management when you need a backup.'**
  String get tipDiary9;

  /// No description provided for @tipDiary10.
  ///
  /// In en, this message translates to:
  /// **'Tags help you group entries by theme or trip.'**
  String get tipDiary10;

  /// No description provided for @tipDiary11.
  ///
  /// In en, this message translates to:
  /// **'Today\'s entry is one tap away from the main diary screen.'**
  String get tipDiary11;

  /// No description provided for @tipDiary12.
  ///
  /// In en, this message translates to:
  /// **'Set a daily reminder in Settings > Notifications to keep the habit.'**
  String get tipDiary12;

  /// No description provided for @tipFinance.
  ///
  /// In en, this message translates to:
  /// **'Switch between day, month and year views. Tap a transaction to edit it or analyze it by category.'**
  String get tipFinance;

  /// No description provided for @tipFinance2.
  ///
  /// In en, this message translates to:
  /// **'Record income and expenses with categories, tags and notes.'**
  String get tipFinance2;

  /// No description provided for @tipFinance3.
  ///
  /// In en, this message translates to:
  /// **'Set monthly budgets per category and watch the progress bar.'**
  String get tipFinance3;

  /// No description provided for @tipFinance4.
  ///
  /// In en, this message translates to:
  /// **'Switch between daily, monthly and yearly periods to analyse spending.'**
  String get tipFinance4;

  /// No description provided for @tipFinance5.
  ///
  /// In en, this message translates to:
  /// **'Mark frequent transactions as favourites for quick access.'**
  String get tipFinance5;

  /// No description provided for @tipFinance6.
  ///
  /// In en, this message translates to:
  /// **'Create recurring transactions for rent, subscriptions or salary.'**
  String get tipFinance6;

  /// No description provided for @tipFinance7.
  ///
  /// In en, this message translates to:
  /// **'Track assets in Patrimony to see your net worth evolve.'**
  String get tipFinance7;

  /// No description provided for @tipFinance8.
  ///
  /// In en, this message translates to:
  /// **'Manage categories with custom colors and icons to personalise reports.'**
  String get tipFinance8;

  /// No description provided for @tipFinance9.
  ///
  /// In en, this message translates to:
  /// **'Export transactions and reports to PDF or Excel from the export menu.'**
  String get tipFinance9;

  /// No description provided for @tipFinance10.
  ///
  /// In en, this message translates to:
  /// **'Use the analytics view to compare income, expenses and savings.'**
  String get tipFinance10;

  /// No description provided for @tipFinance11.
  ///
  /// In en, this message translates to:
  /// **'Choose your currency symbol and decimal places in Settings > Language and region.'**
  String get tipFinance11;

  /// No description provided for @tipFinance12.
  ///
  /// In en, this message translates to:
  /// **'Search movements by description, category or tag.'**
  String get tipFinance12;

  /// No description provided for @tipTrips.
  ///
  /// In en, this message translates to:
  /// **'Save destinations with dates, photos and companions, then open a trip to see its full story.'**
  String get tipTrips;

  /// No description provided for @tipTrips2.
  ///
  /// In en, this message translates to:
  /// **'Add photos to a trip and relive it from the detail screen.'**
  String get tipTrips2;

  /// No description provided for @tipTrips3.
  ///
  /// In en, this message translates to:
  /// **'Set a status to filter your trips: planned, travelling, completed and more.'**
  String get tipTrips3;

  /// No description provided for @tipTrips4.
  ///
  /// In en, this message translates to:
  /// **'Open a trip\'s location in Google Maps with one tap.'**
  String get tipTrips4;

  /// No description provided for @tipTrips5.
  ///
  /// In en, this message translates to:
  /// **'Rate your trips to remember the best ones.'**
  String get tipTrips5;

  /// No description provided for @tipTrips6.
  ///
  /// In en, this message translates to:
  /// **'Mark favourite trips to find them quickly.'**
  String get tipTrips6;

  /// No description provided for @tipTrips7.
  ///
  /// In en, this message translates to:
  /// **'Use tags to group trips by season, type or company.'**
  String get tipTrips7;

  /// No description provided for @tipTrips8.
  ///
  /// In en, this message translates to:
  /// **'Add a description and notes to plan activities and memories.'**
  String get tipTrips8;

  /// No description provided for @tipTrips9.
  ///
  /// In en, this message translates to:
  /// **'Filter trips by status or search by destination.'**
  String get tipTrips9;

  /// No description provided for @tipTrips10.
  ///
  /// In en, this message translates to:
  /// **'Keep start and end dates to see upcoming and past trips in order.'**
  String get tipTrips10;

  /// No description provided for @tipTrips11.
  ///
  /// In en, this message translates to:
  /// **'Your trips also appear in the statistics screen and dashboard.'**
  String get tipTrips11;

  /// No description provided for @tipTrips12.
  ///
  /// In en, this message translates to:
  /// **'Plan trip dates alongside events in the calendar.'**
  String get tipTrips12;

  /// No description provided for @tipParking.
  ///
  /// In en, this message translates to:
  /// **'Save your vehicle\'s location and a photo so you can find it again from the parking record.'**
  String get tipParking;

  /// No description provided for @tipParking2.
  ///
  /// In en, this message translates to:
  /// **'Save a photo of your parking spot to recognise it when you return.'**
  String get tipParking2;

  /// No description provided for @tipParking3.
  ///
  /// In en, this message translates to:
  /// **'Add the spot label, floor or street to find the car faster.'**
  String get tipParking3;

  /// No description provided for @tipParking4.
  ///
  /// In en, this message translates to:
  /// **'Register the vehicle plate when you use several cars.'**
  String get tipParking4;

  /// No description provided for @tipParking5.
  ///
  /// In en, this message translates to:
  /// **'Tap a parking record to open its location on the map.'**
  String get tipParking5;

  /// No description provided for @tipParking6.
  ///
  /// In en, this message translates to:
  /// **'The parking timer shows how long the vehicle has been parked.'**
  String get tipParking6;

  /// No description provided for @tipParking7.
  ///
  /// In en, this message translates to:
  /// **'Keep a history of past parking records and clear old ones.'**
  String get tipParking7;

  /// No description provided for @tipParking8.
  ///
  /// In en, this message translates to:
  /// **'Add notes about tickets, floor or payment details.'**
  String get tipParking8;

  /// No description provided for @tipParking9.
  ///
  /// In en, this message translates to:
  /// **'Search parking records by address, spot or plate.'**
  String get tipParking9;

  /// No description provided for @tipParking10.
  ///
  /// In en, this message translates to:
  /// **'The map picker lets you fine-tune the exact parked location.'**
  String get tipParking10;

  /// No description provided for @tipParking11.
  ///
  /// In en, this message translates to:
  /// **'Use the current location button when saving a new parking record.'**
  String get tipParking11;

  /// No description provided for @tipParking12.
  ///
  /// In en, this message translates to:
  /// **'Parking records stay private and encrypted like the rest of your data.'**
  String get tipParking12;

  /// No description provided for @tipMedia.
  ///
  /// In en, this message translates to:
  /// **'Track movies and series with their status. You can change the catalogue source in Settings > Data sources.'**
  String get tipMedia;

  /// No description provided for @tipMedia2.
  ///
  /// In en, this message translates to:
  /// **'Track movies and series with statuses like watching, planned or completed.'**
  String get tipMedia2;

  /// No description provided for @tipMedia3.
  ///
  /// In en, this message translates to:
  /// **'Rate what you watch to build your personal ranking.'**
  String get tipMedia3;

  /// No description provided for @tipMedia4.
  ///
  /// In en, this message translates to:
  /// **'Keep season and episode counts for series to follow your progress.'**
  String get tipMedia4;

  /// No description provided for @tipMedia5.
  ///
  /// In en, this message translates to:
  /// **'Search the catalogue by title and add results with one tap.'**
  String get tipMedia5;

  /// No description provided for @tipMedia6.
  ///
  /// In en, this message translates to:
  /// **'Switch between the built-in catalogue and TMDB in Settings > Data sources.'**
  String get tipMedia6;

  /// No description provided for @tipMedia7.
  ///
  /// In en, this message translates to:
  /// **'Genres and overview help you choose what to watch next.'**
  String get tipMedia7;

  /// No description provided for @tipMedia8.
  ///
  /// In en, this message translates to:
  /// **'Add personal notes with your impressions after watching.'**
  String get tipMedia8;

  /// No description provided for @tipMedia9.
  ///
  /// In en, this message translates to:
  /// **'Use the statistics screen to see your favourite genres and totals.'**
  String get tipMedia9;

  /// No description provided for @tipMedia10.
  ///
  /// In en, this message translates to:
  /// **'Filter your library by media type or status.'**
  String get tipMedia10;

  /// No description provided for @tipMedia11.
  ///
  /// In en, this message translates to:
  /// **'Import titles directly from search results without typing all details.'**
  String get tipMedia11;

  /// No description provided for @tipMedia12.
  ///
  /// In en, this message translates to:
  /// **'Mark titles as favourites to keep them at hand.'**
  String get tipMedia12;

  /// No description provided for @tipGames.
  ///
  /// In en, this message translates to:
  /// **'Add games with their platform and status, and check your statistics from the chart icon.'**
  String get tipGames;

  /// No description provided for @tipGames2.
  ///
  /// In en, this message translates to:
  /// **'Add games from search results and choose the platforms you own.'**
  String get tipGames2;

  /// No description provided for @tipGames3.
  ///
  /// In en, this message translates to:
  /// **'Track statuses such as playing, completed, pending or dropped.'**
  String get tipGames3;

  /// No description provided for @tipGames4.
  ///
  /// In en, this message translates to:
  /// **'Rate games and keep personal notes about your experience.'**
  String get tipGames4;

  /// No description provided for @tipGames5.
  ///
  /// In en, this message translates to:
  /// **'Filter your library by platform or status.'**
  String get tipGames5;

  /// No description provided for @tipGames6.
  ///
  /// In en, this message translates to:
  /// **'Use the statistics screen to see how many games you finished.'**
  String get tipGames6;

  /// No description provided for @tipGames7.
  ///
  /// In en, this message translates to:
  /// **'Switch between CheapShark and RAWG in Settings > Data sources.'**
  String get tipGames7;

  /// No description provided for @tipGames8.
  ///
  /// In en, this message translates to:
  /// **'Genres and release year help you organise your backlog.'**
  String get tipGames8;

  /// No description provided for @tipGames9.
  ///
  /// In en, this message translates to:
  /// **'Search by title to add games without filling metadata by hand.'**
  String get tipGames9;

  /// No description provided for @tipGames10.
  ///
  /// In en, this message translates to:
  /// **'Mark favourites to build a shortlist for your next session.'**
  String get tipGames10;

  /// No description provided for @tipGames11.
  ///
  /// In en, this message translates to:
  /// **'Keep notes about achievements, difficulty or tips.'**
  String get tipGames11;

  /// No description provided for @tipGames12.
  ///
  /// In en, this message translates to:
  /// **'Review your backlog regularly to decide what to play next.'**
  String get tipGames12;

  /// No description provided for @tipBooks.
  ///
  /// In en, this message translates to:
  /// **'Update your current page as you read to keep track of your reading progress.'**
  String get tipBooks;

  /// No description provided for @tipBooks2.
  ///
  /// In en, this message translates to:
  /// **'Search Open Library or Google Books to add books with covers and metadata.'**
  String get tipBooks2;

  /// No description provided for @tipBooks3.
  ///
  /// In en, this message translates to:
  /// **'Update your current page to see reading progress.'**
  String get tipBooks3;

  /// No description provided for @tipBooks4.
  ///
  /// In en, this message translates to:
  /// **'Track status: want to read, reading, completed or paused.'**
  String get tipBooks4;

  /// No description provided for @tipBooks5.
  ///
  /// In en, this message translates to:
  /// **'Rate books and write personal notes after reading.'**
  String get tipBooks5;

  /// No description provided for @tipBooks6.
  ///
  /// In en, this message translates to:
  /// **'Organise books with categories and tags.'**
  String get tipBooks6;

  /// No description provided for @tipBooks7.
  ///
  /// In en, this message translates to:
  /// **'Filter your library by status or search by title and author.'**
  String get tipBooks7;

  /// No description provided for @tipBooks8.
  ///
  /// In en, this message translates to:
  /// **'The statistics screen shows pages read and favourite genres.'**
  String get tipBooks8;

  /// No description provided for @tipBooks9.
  ///
  /// In en, this message translates to:
  /// **'Switch the book catalogue source in Settings > Data sources.'**
  String get tipBooks9;

  /// No description provided for @tipBooks10.
  ///
  /// In en, this message translates to:
  /// **'Set a page count to get a percentage progress bar.'**
  String get tipBooks10;

  /// No description provided for @tipBooks11.
  ///
  /// In en, this message translates to:
  /// **'Mark favourites to keep your next reads close.'**
  String get tipBooks11;

  /// No description provided for @tipBooks12.
  ///
  /// In en, this message translates to:
  /// **'Record quotes or reflections in the notes field.'**
  String get tipBooks12;

  /// No description provided for @tipMedications.
  ///
  /// In en, this message translates to:
  /// **'Schedule routines with daily times and mark each dose from the main screen.'**
  String get tipMedications;

  /// No description provided for @tipMedications2.
  ///
  /// In en, this message translates to:
  /// **'Choose between medication and supplement for each record.'**
  String get tipMedications2;

  /// No description provided for @tipMedications3.
  ///
  /// In en, this message translates to:
  /// **'Record dose, method and time to keep a reliable history.'**
  String get tipMedications3;

  /// No description provided for @tipMedications4.
  ///
  /// In en, this message translates to:
  /// **'Set daily schedule times and mark each dose from the main screen.'**
  String get tipMedications4;

  /// No description provided for @tipMedications5.
  ///
  /// In en, this message translates to:
  /// **'Use notes to remember instructions or side effects.'**
  String get tipMedications5;

  /// No description provided for @tipMedications6.
  ///
  /// In en, this message translates to:
  /// **'Filter by date to review what you took on a specific day.'**
  String get tipMedications6;

  /// No description provided for @tipMedications7.
  ///
  /// In en, this message translates to:
  /// **'Search medications by name, dose or notes.'**
  String get tipMedications7;

  /// No description provided for @tipMedications8.
  ///
  /// In en, this message translates to:
  /// **'The today view shows pending and completed doses.'**
  String get tipMedications8;

  /// No description provided for @tipMedications9.
  ///
  /// In en, this message translates to:
  /// **'Keep a consistent schedule to avoid missing doses.'**
  String get tipMedications9;

  /// No description provided for @tipMedications10.
  ///
  /// In en, this message translates to:
  /// **'Add multiple daily times for split doses.'**
  String get tipMedications10;

  /// No description provided for @tipMedications11.
  ///
  /// In en, this message translates to:
  /// **'Check the history before appointments to describe your routine.'**
  String get tipMedications11;

  /// No description provided for @tipMedications12.
  ///
  /// In en, this message translates to:
  /// **'Notifications remind you when a scheduled dose is due.'**
  String get tipMedications12;

  /// No description provided for @tipGym.
  ///
  /// In en, this message translates to:
  /// **'Log workouts and weights to follow your personal records over time.'**
  String get tipGym;

  /// No description provided for @tipGym2.
  ///
  /// In en, this message translates to:
  /// **'Choose the activity type: strength, cardio, mobility or other.'**
  String get tipGym2;

  /// No description provided for @tipGym3.
  ///
  /// In en, this message translates to:
  /// **'Record duration and intensity to compare sessions.'**
  String get tipGym3;

  /// No description provided for @tipGym4.
  ///
  /// In en, this message translates to:
  /// **'Add notes about exercises, sets or how you felt.'**
  String get tipGym4;

  /// No description provided for @tipGym5.
  ///
  /// In en, this message translates to:
  /// **'Use the statistics screen to see weekly volume and trends.'**
  String get tipGym5;

  /// No description provided for @tipGym6.
  ///
  /// In en, this message translates to:
  /// **'Filter workouts by date to review your week.'**
  String get tipGym6;

  /// No description provided for @tipGym7.
  ///
  /// In en, this message translates to:
  /// **'Search sessions by title or notes.'**
  String get tipGym7;

  /// No description provided for @tipGym8.
  ///
  /// In en, this message translates to:
  /// **'Log workouts right after training for accurate records.'**
  String get tipGym8;

  /// No description provided for @tipGym9.
  ///
  /// In en, this message translates to:
  /// **'Track personal records over time to stay motivated.'**
  String get tipGym9;

  /// No description provided for @tipGym10.
  ///
  /// In en, this message translates to:
  /// **'Mix strength, cardio and mobility for a balanced routine.'**
  String get tipGym10;

  /// No description provided for @tipGym11.
  ///
  /// In en, this message translates to:
  /// **'Duration is stored in minutes, so you can compare sessions easily.'**
  String get tipGym11;

  /// No description provided for @tipGym12.
  ///
  /// In en, this message translates to:
  /// **'Review your gym history before planning the next week.'**
  String get tipGym12;

  /// No description provided for @weeklyReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Weekly review'**
  String get weeklyReviewTitle;

  /// No description provided for @weeklyReviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A quick check-in to close the week and prepare the next one.'**
  String get weeklyReviewSubtitle;

  /// No description provided for @weeklyReviewOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue tasks'**
  String get weeklyReviewOverdue;

  /// No description provided for @weeklyReviewDueThisWeek.
  ///
  /// In en, this message translates to:
  /// **'Due this week'**
  String get weeklyReviewDueThisWeek;

  /// No description provided for @weeklyReviewProjects.
  ///
  /// In en, this message translates to:
  /// **'Active projects'**
  String get weeklyReviewProjects;

  /// No description provided for @weeklyReviewGoals.
  ///
  /// In en, this message translates to:
  /// **'Goals in progress'**
  String get weeklyReviewGoals;

  /// No description provided for @weeklyReviewEvents.
  ///
  /// In en, this message translates to:
  /// **'This week\'s events'**
  String get weeklyReviewEvents;

  /// No description provided for @weeklyReviewFinance.
  ///
  /// In en, this message translates to:
  /// **'This month\'s finances'**
  String get weeklyReviewFinance;

  /// No description provided for @weeklyReviewNotes.
  ///
  /// In en, this message translates to:
  /// **'Recent notes'**
  String get weeklyReviewNotes;

  /// No description provided for @weeklyReviewNoOverdue.
  ///
  /// In en, this message translates to:
  /// **'You have no overdue tasks.'**
  String get weeklyReviewNoOverdue;

  /// No description provided for @weeklyReviewNoDueThisWeek.
  ///
  /// In en, this message translates to:
  /// **'No pending tasks due this week.'**
  String get weeklyReviewNoDueThisWeek;

  /// No description provided for @weeklyReviewNoProjects.
  ///
  /// In en, this message translates to:
  /// **'There are no active projects.'**
  String get weeklyReviewNoProjects;

  /// No description provided for @weeklyReviewNoGoals.
  ///
  /// In en, this message translates to:
  /// **'There are no goals in progress.'**
  String get weeklyReviewNoGoals;

  /// No description provided for @weeklyReviewNoEvents.
  ///
  /// In en, this message translates to:
  /// **'There are no events this week.'**
  String get weeklyReviewNoEvents;

  /// No description provided for @weeklyReviewNoNotes.
  ///
  /// In en, this message translates to:
  /// **'There are no recent notes.'**
  String get weeklyReviewNoNotes;

  /// No description provided for @weeklyReviewOpenTasks.
  ///
  /// In en, this message translates to:
  /// **'Open tasks'**
  String get weeklyReviewOpenTasks;

  /// No description provided for @weeklyReviewOpenProjects.
  ///
  /// In en, this message translates to:
  /// **'Open projects'**
  String get weeklyReviewOpenProjects;

  /// No description provided for @weeklyReviewOpenGoals.
  ///
  /// In en, this message translates to:
  /// **'Open goals'**
  String get weeklyReviewOpenGoals;

  /// No description provided for @weeklyReviewOpenFinance.
  ///
  /// In en, this message translates to:
  /// **'Open finance'**
  String get weeklyReviewOpenFinance;

  /// No description provided for @weeklyReviewOpenEvents.
  ///
  /// In en, this message translates to:
  /// **'Open calendar'**
  String get weeklyReviewOpenEvents;

  /// No description provided for @weeklyReviewOpenNotes.
  ///
  /// In en, this message translates to:
  /// **'Open notes'**
  String get weeklyReviewOpenNotes;

  /// No description provided for @weeklyReviewSummaryOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get weeklyReviewSummaryOverdue;

  /// No description provided for @weeklyReviewSummaryDue.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get weeklyReviewSummaryDue;

  /// No description provided for @weeklyReviewSummaryProjects.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get weeklyReviewSummaryProjects;

  /// No description provided for @weeklyReviewSummaryCompleted.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get weeklyReviewSummaryCompleted;

  /// No description provided for @weeklyReviewProjectNoDeadline.
  ///
  /// In en, this message translates to:
  /// **'No deadline'**
  String get weeklyReviewProjectNoDeadline;

  /// No description provided for @weeklyReviewProjectsWithoutNext.
  ///
  /// In en, this message translates to:
  /// **'{count} active project(s) have no pending task. Add a next step.'**
  String weeklyReviewProjectsWithoutNext(int count);

  /// No description provided for @updatePolicyGraceNote.
  ///
  /// In en, this message translates to:
  /// **'You have a maximum of 24 hours to update. If the deadline passes without updating, the app will be completely locked.'**
  String get updatePolicyGraceNote;

  /// No description provided for @updatePolicyGraceExpired.
  ///
  /// In en, this message translates to:
  /// **'The 24-hour update window has ended. The app will stay locked until you install the new version.'**
  String get updatePolicyGraceExpired;

  /// No description provided for @appMaintenanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Maintenance in progress'**
  String get appMaintenanceTitle;

  /// No description provided for @appMaintenanceMessage.
  ///
  /// In en, this message translates to:
  /// **'The app is temporarily under maintenance. Please try again in a few minutes.'**
  String get appMaintenanceMessage;

  /// No description provided for @appMaintenanceRetry.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get appMaintenanceRetry;

  /// No description provided for @moduleDisabledTitle.
  ///
  /// In en, this message translates to:
  /// **'Module disabled'**
  String get moduleDisabledTitle;

  /// No description provided for @moduleDisabledMessage.
  ///
  /// In en, this message translates to:
  /// **'The administrator has temporarily disabled {module}.'**
  String moduleDisabledMessage(String module);

  /// No description provided for @detailPlanning.
  ///
  /// In en, this message translates to:
  /// **'Planning'**
  String get detailPlanning;

  /// No description provided for @detailPace.
  ///
  /// In en, this message translates to:
  /// **'Pace and projection'**
  String get detailPace;

  /// No description provided for @detailRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get detailRemaining;

  /// No description provided for @detailDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'Days left'**
  String get detailDaysLeft;

  /// No description provided for @detailProjectedProgress.
  ///
  /// In en, this message translates to:
  /// **'Projected progress'**
  String get detailProjectedProgress;

  /// No description provided for @detailSearchRelations.
  ///
  /// In en, this message translates to:
  /// **'Search linked items...'**
  String get detailSearchRelations;

  /// No description provided for @detailSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get detailSummary;

  /// No description provided for @availableVariablesLabel.
  ///
  /// In en, this message translates to:
  /// **'Available variables:'**
  String get availableVariablesLabel;

  /// No description provided for @previewLabel.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get previewLabel;

  /// No description provided for @notificationPreviewTimestamp.
  ///
  /// In en, this message translates to:
  /// **'now · 2h'**
  String get notificationPreviewTimestamp;

  /// No description provided for @settingsInfoSupportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Help, version and reset'**
  String get settingsInfoSupportSubtitle;

  /// No description provided for @showKey.
  ///
  /// In en, this message translates to:
  /// **'Show key'**
  String get showKey;

  /// No description provided for @hideKey.
  ///
  /// In en, this message translates to:
  /// **'Hide key'**
  String get hideKey;

  /// No description provided for @exportReadableData.
  ///
  /// In en, this message translates to:
  /// **'Export readable data'**
  String get exportReadableData;

  /// No description provided for @exportReadableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Creates a ZIP with your documents and daily plans as readable JSON. Attachments, settings, trash and backups are not included.'**
  String get exportReadableSubtitle;

  /// No description provided for @exportReadableConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Export unencrypted data?'**
  String get exportReadableConfirmTitle;

  /// No description provided for @exportReadableConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The ZIP file will not be encrypted and anyone who receives it can read its contents. Share it only over a secure channel.'**
  String get exportReadableConfirmBody;

  /// No description provided for @exportReadableCreated.
  ///
  /// In en, this message translates to:
  /// **'Readable data exported. Share it carefully.'**
  String get exportReadableCreated;

  /// No description provided for @financeImport.
  ///
  /// In en, this message translates to:
  /// **'Import transactions'**
  String get financeImport;

  /// No description provided for @financeImportAction.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get financeImportAction;

  /// No description provided for @financeImportConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Import transactions?'**
  String get financeImportConfirmTitle;

  /// No description provided for @financeImportValidRows.
  ///
  /// In en, this message translates to:
  /// **'Valid transactions: {count}'**
  String financeImportValidRows(int count);

  /// No description provided for @financeImportSkippedRows.
  ///
  /// In en, this message translates to:
  /// **'Skipped rows: {count}'**
  String financeImportSkippedRows(int count);

  /// No description provided for @financeImportHint.
  ///
  /// In en, this message translates to:
  /// **'New categories will be created automatically.'**
  String get financeImportHint;

  /// No description provided for @financeImportInvalidFormat.
  ///
  /// In en, this message translates to:
  /// **'The file does not have the expected format. Use CSV or XLSX with Date, Type, Amount and, optionally, Category, Description and Notes columns.'**
  String get financeImportInvalidFormat;

  /// No description provided for @financeImportTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The file exceeds the 8 MB limit.'**
  String get financeImportTooLarge;

  /// No description provided for @financeImportTooManyRows.
  ///
  /// In en, this message translates to:
  /// **'The file exceeds the 5,000-row limit.'**
  String get financeImportTooManyRows;

  /// No description provided for @financeImportNoValidRows.
  ///
  /// In en, this message translates to:
  /// **'No valid transactions were found in the file.'**
  String get financeImportNoValidRows;

  /// No description provided for @financeImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Transactions imported: {count}'**
  String financeImportSuccess(int count);

  /// No description provided for @financeImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not import transactions.'**
  String get financeImportFailed;

  /// No description provided for @portableBackupNever.
  ///
  /// In en, this message translates to:
  /// **'Portable backup: you have not exported one yet. Export one so you can recover your data on another device.'**
  String get portableBackupNever;

  /// No description provided for @portableBackupLast.
  ///
  /// In en, this message translates to:
  /// **'Last portable backup: {date}'**
  String portableBackupLast(String date);

  /// No description provided for @portableBackupStale.
  ///
  /// In en, this message translates to:
  /// **'Last portable backup: {date} (over 30 days ago). Export a new one.'**
  String portableBackupStale(String date);

  /// No description provided for @notifChannelBackupName.
  ///
  /// In en, this message translates to:
  /// **'Portable backup'**
  String get notifChannelBackupName;

  /// No description provided for @notifChannelBackupDesc.
  ///
  /// In en, this message translates to:
  /// **'Reminder to export a portable backup'**
  String get notifChannelBackupDesc;

  /// No description provided for @backupReminderSection.
  ///
  /// In en, this message translates to:
  /// **'BACKUP'**
  String get backupReminderSection;

  /// No description provided for @backupReminderTitle.
  ///
  /// In en, this message translates to:
  /// **'Portable backup reminder'**
  String get backupReminderTitle;

  /// No description provided for @backupReminderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notifies 30 days after exporting a portable backup'**
  String get backupReminderSubtitle;

  /// No description provided for @backupReminderNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'Portable backup'**
  String get backupReminderNotificationTitle;

  /// No description provided for @backupReminderNotificationBody.
  ///
  /// In en, this message translates to:
  /// **'It has been 30 days since your last portable backup. Export a new one in Management of data.'**
  String get backupReminderNotificationBody;

  /// No description provided for @financeReusePreviousBudget.
  ///
  /// In en, this message translates to:
  /// **'Reuse previous month'**
  String get financeReusePreviousBudget;

  /// No description provided for @licensesPackagesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 package} other{{count} packages}}'**
  String licensesPackagesCount(int count);

  /// No description provided for @licensesFontsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 font} other{{count} fonts}}'**
  String licensesFontsCount(int count);

  /// No description provided for @licensesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search packages or licenses…'**
  String get licensesSearchHint;

  /// No description provided for @licensesResultCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No results} =1{1 result} other{{count} results}}'**
  String licensesResultCount(int count);

  /// No description provided for @licensesFontsSection.
  ///
  /// In en, this message translates to:
  /// **'Fonts'**
  String get licensesFontsSection;

  /// No description provided for @licensesFontsSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Typefaces bundled with the application'**
  String get licensesFontsSectionSubtitle;

  /// No description provided for @licensesFontsTitle.
  ///
  /// In en, this message translates to:
  /// **'Bundled fonts'**
  String get licensesFontsTitle;

  /// No description provided for @licensesPackagesSection.
  ///
  /// In en, this message translates to:
  /// **'Packages'**
  String get licensesPackagesSection;

  /// No description provided for @licensesPackagesSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Flutter, Dart, plugins and engine components'**
  String get licensesPackagesSectionSubtitle;

  /// No description provided for @licensesEntriesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 license} other{{count} licenses}}'**
  String licensesEntriesCount(int count);

  /// No description provided for @licensesOtherType.
  ///
  /// In en, this message translates to:
  /// **'Other license'**
  String get licensesOtherType;

  /// No description provided for @licensesSearchEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'No packages or fonts match “{query}”.'**
  String licensesSearchEmptyMessage(String query);

  /// No description provided for @licensesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'The licenses could not be loaded.'**
  String get licensesLoadFailed;

  /// No description provided for @licensesLoadFailedHint.
  ///
  /// In en, this message translates to:
  /// **'Licenses are read from the app\'s local registry. Please try again.'**
  String get licensesLoadFailedHint;

  /// No description provided for @licensesTextSection.
  ///
  /// In en, this message translates to:
  /// **'License text'**
  String get licensesTextSection;

  /// No description provided for @licensesTextSectionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Full text bundled with the application'**
  String get licensesTextSectionSubtitle;

  /// No description provided for @licensesCopyAll.
  ///
  /// In en, this message translates to:
  /// **'Copy licenses'**
  String get licensesCopyAll;

  /// No description provided for @licensesFooterNote.
  ///
  /// In en, this message translates to:
  /// **'Texts are loaded from the app, offline. SGI\'s own license is under “View full license”.'**
  String get licensesFooterNote;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
