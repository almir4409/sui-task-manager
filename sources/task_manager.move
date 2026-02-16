module task_manager::task_manager {
// === Imports ===
    use sui::event;
    use std::string::String;
    use std::option::{Self, Option};

    // === Errors ===
    const ETaskNotPending: u64 = 1;
    const ENotTaskCreator: u64 = 2;
    const ETaskAlreadyAssigned: u64 = 3;
    const ENotAssignee: u64 = 4;

    // === Constants ===
    const POINTS_FOR_LEVEL_2: u64 = 100;
    const POINTS_FOR_LEVEL_3: u64 = 250;
    const POINTS_FOR_LEVEL_4: u64 = 500;
    const POINTS_FOR_LEVEL_5: u64 = 1000;

    // === Task Status ===
    const STATUS_PENDING: u8 = 0;
    const STATUS_COMPLETED: u8 = 1;

    // === Structs ===
    
    // One Time Witness for Publisher
    public struct TASK_MANAGER has drop {}

    // Task object
    public struct Task has key, store {
        id: UID,
        title: String,
        description: String,
        reward_points: u64,
        status: u8,
        creator: address,
        assignee: Option<address>,
    }

    // User Profile to track statistics
    public struct UserProfile has key, store {
        id: UID,
        owner: address,
        total_tasks_completed: u64,
        total_points_earned: u64,
        level: u8,
    }

    // === Events ===
    
    public struct TaskCreated has copy, drop {
        task_id: ID,
        title: String,
        creator: address,
        reward_points: u64,
    }

    public struct TaskAssigned has copy, drop {
        task_id: ID,
        assignee: address,
    }

    public struct TaskCompleted has copy, drop {
        task_id: ID,
        assignee: address,
        points_awarded: u64,
    }

    public struct UserLeveledUp has copy, drop {
        user: address,
        new_level: u8,
        total_points: u64,
    }
    // === Init Function ===
    
    /// Runs once when the module is published
    fun init(otw: TASK_MANAGER, ctx: &mut TxContext) {
        // Create and share the Publisher object
        let publisher = sui::package::claim(otw, ctx);
        transfer::public_transfer(publisher, ctx.sender());
    }
    // === Helper Functions ===
    
    /// Create a new user profile
    public fun create_user_profile(ctx: &mut TxContext) {
        let profile = UserProfile {
            id: object::new(ctx),
            owner: ctx.sender(),
            total_tasks_completed: 0,
            total_points_earned: 0,
            level: 1,
        };
        
        transfer::transfer(profile, ctx.sender());
    }
    // === Public Functions ===
    
    /// Create a new task with reward points
    public fun create_task(
        title: String,
        description: String,
        reward_points: u64,
        ctx: &mut TxContext
    ) {
        let task_id = object::new(ctx);
        let task_id_address = object::uid_to_inner(&task_id);
        
        let task = Task {
            id: task_id,
            title,
            description,
            reward_points,
            status: STATUS_PENDING,
            creator: ctx.sender(),
            assignee: option::none(),
        };
        
        // Emit event
        event::emit(TaskCreated {
            task_id: task_id_address,
            title: task.title,
            creator: task.creator,
            reward_points: task.reward_points,
        });
        
        // Transfer task to creator
        transfer::transfer(task, ctx.sender());
    }   
    /// Assign a task to a specific user
    public fun assign_task(
        task: &mut Task,
        assignee: address,
        ctx: &TxContext
    ) {
        // Only creator can assign
        assert!(task.creator == ctx.sender(), ENotTaskCreator);
        // Task must be pending
        assert!(task.status == STATUS_PENDING, ETaskNotPending);
        // Task must not already be assigned
        assert!(option::is_none(&task.assignee), ETaskAlreadyAssigned);
        
        task.assignee = option::some(assignee);
        
        // Emit event
        event::emit(TaskAssigned {
            task_id: object::uid_to_inner(&task.id),
            assignee,
        });
    }
    /// Complete a task and award points to the user
    public fun complete_task(
        task: &mut Task,
        profile: &mut UserProfile,
        ctx: &TxContext
    ) {
        // Task must be pending
        assert!(task.status == STATUS_PENDING, ETaskNotPending);
        
        // Check if task is assigned
        if (option::is_some(&task.assignee)) {
            // If assigned, only assignee can complete it
            let assignee = option::borrow(&task.assignee);
            assert!(*assignee == ctx.sender(), ENotAssignee);
        } else {
            // If not assigned, only creator can complete it
            assert!(task.creator == ctx.sender(), ENotTaskCreator);
        };
        
        // Mark task as completed
        task.status = STATUS_COMPLETED;
        
        // Award points to user
        profile.total_points_earned = profile.total_points_earned + task.reward_points;
        profile.total_tasks_completed = profile.total_tasks_completed + 1;
        
        // Check if user should level up
        let old_level = profile.level;
        update_user_level(profile);
        
        // Emit task completed event
        event::emit(TaskCompleted {
            task_id: object::uid_to_inner(&task.id),
            assignee: ctx.sender(),
            points_awarded: task.reward_points,
        });
        
        // Emit level up event if leveled up
        if (profile.level > old_level) {
            event::emit(UserLeveledUp {
                user: ctx.sender(),
                new_level: profile.level,
                total_points: profile.total_points_earned,
            });
        };
    }
    /// Internal function to check and update user level based on points
    fun update_user_level(profile: &mut UserProfile) {
        let points = profile.total_points_earned;
        
        if (points >= POINTS_FOR_LEVEL_5) {
            profile.level = 5;
        } else if (points >= POINTS_FOR_LEVEL_4) {
            profile.level = 4;
        } else if (points >= POINTS_FOR_LEVEL_3) {
            profile.level = 3;
        } else if (points >= POINTS_FOR_LEVEL_2) {
            profile.level = 2;
        } else {
            profile.level = 1;
        };
    }
    // === Getter Functions ===
    
    /// Get task title
    public fun get_task_title(task: &Task): String {
        task.title
    }
    
    /// Get task description
    public fun get_task_description(task: &Task): String {
        task.description
    }
    
    /// Get task reward points
    public fun get_task_reward_points(task: &Task): u64 {
        task.reward_points
    }
    
    /// Get task status
    public fun get_task_status(task: &Task): u8 {
        task.status
    }
    
    /// Check if task is pending
    public fun is_task_pending(task: &Task): bool {
        task.status == STATUS_PENDING
    }
    
    /// Check if task is completed
    public fun is_task_completed(task: &Task): bool {
        task.status == STATUS_COMPLETED
    }
    
    /// Get task creator
    public fun get_task_creator(task: &Task): address {
        task.creator
    }
    
    /// Get user profile level
    public fun get_user_level(profile: &UserProfile): u8 {
        profile.level
    }
    
    /// Get user total points
    public fun get_user_points(profile: &UserProfile): u64 {
        profile.total_points_earned
    }
    
    /// Get user total tasks completed
    public fun get_user_tasks_completed(profile: &UserProfile): u64 {
        profile.total_tasks_completed
    }
}