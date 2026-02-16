#[test_only]
module task_manager::task_manager_tests {
    use task_manager::task_manager::{Self, Task, UserProfile};
    use sui::test_scenario::{Self as ts, Scenario};
    use std::string;

    // Test addresses
    const ADMIN: address = @0xAD;
    const USER1: address = @0xB1;
    const USER2: address = @0xB2;

    // Helper function to create a test scenario
    fun setup_test(): Scenario {
        ts::begin(ADMIN)
    }

    #[test]
    fun test_create_user_profile() {
        let mut scenario = setup_test();
        
        // User1 creates a profile
        ts::next_tx(&mut scenario, USER1);
        {
            task_manager::create_user_profile(ts::ctx(&mut scenario));
        };
        
        // Check profile was created
        ts::next_tx(&mut scenario, USER1);
        {
            let profile = ts::take_from_sender<UserProfile>(&scenario);
            assert!(task_manager::get_user_level(&profile) == 1, 0);
            assert!(task_manager::get_user_points(&profile) == 0, 1);
            assert!(task_manager::get_user_tasks_completed(&profile) == 0, 2);
            ts::return_to_sender(&scenario, profile);
        };
        
        ts::end(scenario);
    }

    #[test]
    fun test_create_task() {
        let mut scenario = setup_test();
        
        // USER1 creates a task
        ts::next_tx(&mut scenario, USER1);
        {
            let title = string::utf8(b"Complete homework");
            let description = string::utf8(b"Math assignment chapter 5");
            task_manager::create_task(title, description, 50, ts::ctx(&mut scenario));
        };
        
        // Check task was created
        ts::next_tx(&mut scenario, USER1);
        {
            let task = ts::take_from_sender<Task>(&scenario);
            assert!(task_manager::get_task_reward_points(&task) == 50, 0);
            assert!(task_manager::is_task_pending(&task), 1);
            assert!(task_manager::get_task_creator(&task) == USER1, 2);
            ts::return_to_sender(&scenario, task);
        };
        
        ts::end(scenario);
    }

    #[test]
    fun test_assign_task() {
        let mut scenario = setup_test();
        
        // USER1 creates a task
        ts::next_tx(&mut scenario, USER1);
        {
            let title = string::utf8(b"Write report");
            let description = string::utf8(b"Q4 sales report");
            task_manager::create_task(title, description, 100, ts::ctx(&mut scenario));
        };
        
        // USER1 assigns task to USER2
        ts::next_tx(&mut scenario, USER1);
        {
            let mut task = ts::take_from_sender<Task>(&scenario);
            task_manager::assign_task(&mut task, USER2, ts::ctx(&mut scenario));
            ts::return_to_sender(&scenario, task);
        };
        
        ts::end(scenario);
    }

    #[test]
    fun test_complete_task_and_earn_points() {
        let mut scenario = setup_test();
        
        // USER1 creates profile
        ts::next_tx(&mut scenario, USER1);
        {
            task_manager::create_user_profile(ts::ctx(&mut scenario));
        };
        
        // USER1 creates a task
        ts::next_tx(&mut scenario, USER1);
        {
            let title = string::utf8(b"Code review");
            let description = string::utf8(b"Review PR #123");
            task_manager::create_task(title, description, 75, ts::ctx(&mut scenario));
        };
        
        // USER1 completes their own task
        ts::next_tx(&mut scenario, USER1);
        {
            let mut task = ts::take_from_sender<Task>(&scenario);
            let mut profile = ts::take_from_sender<UserProfile>(&scenario);
            
            task_manager::complete_task(&mut task, &mut profile, ts::ctx(&mut scenario));
            
            // Check points were awarded
            assert!(task_manager::get_user_points(&profile) == 75, 0);
            assert!(task_manager::get_user_tasks_completed(&profile) == 1, 1);
            assert!(task_manager::is_task_completed(&task), 2);
            
            ts::return_to_sender(&scenario, task);
            ts::return_to_sender(&scenario, profile);
        };
        
        ts::end(scenario);
    }

    #[test]
    fun test_level_up() {
        let mut scenario = setup_test();
        
        // USER1 creates profile
        ts::next_tx(&mut scenario, USER1);
        {
            task_manager::create_user_profile(ts::ctx(&mut scenario));
        };
        
        // Create and complete a task worth 150 points (should reach level 2)
        ts::next_tx(&mut scenario, USER1);
        {
            let title = string::utf8(b"Big task");
            let description = string::utf8(b"Important work");
            task_manager::create_task(title, description, 150, ts::ctx(&mut scenario));
        };
        
        ts::next_tx(&mut scenario, USER1);
        {
            let mut task = ts::take_from_sender<Task>(&scenario);
            let mut profile = ts::take_from_sender<UserProfile>(&scenario);
            
            task_manager::complete_task(&mut task, &mut profile, ts::ctx(&mut scenario));
            
            // Should be level 2 now (100+ points)
            assert!(task_manager::get_user_level(&profile) == 2, 0);
            assert!(task_manager::get_user_points(&profile) == 150, 1);
            
            ts::return_to_sender(&scenario, task);
            ts::return_to_sender(&scenario, profile);
        };
        
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = 2)]
    fun test_assign_task_fail_not_creator() {
        let mut scenario = setup_test();
        
        // USER1 creates a task
        ts::next_tx(&mut scenario, USER1);
        {
            let title = string::utf8(b"Task");
            let description = string::utf8(b"Description");
            task_manager::create_task(title, description, 50, ts::ctx(&mut scenario));
        };
        
        // USER2 tries to assign USER1's task (should fail)
        ts::next_tx(&mut scenario, USER2);
        {
            let mut task = ts::take_from_address<Task>(&scenario, USER1);
            task_manager::assign_task(&mut task, USER2, ts::ctx(&mut scenario));
            ts::return_to_address(USER1, task);
        };
        
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = 1)]
    fun test_complete_task_twice_fails() {
        let mut scenario = setup_test();
        
        // USER1 creates profile and task
        ts::next_tx(&mut scenario, USER1);
        {
            task_manager::create_user_profile(ts::ctx(&mut scenario));
        };
        
        ts::next_tx(&mut scenario, USER1);
        {
            let title = string::utf8(b"Task");
            let description = string::utf8(b"Description");
            task_manager::create_task(title, description, 50, ts::ctx(&mut scenario));
        };
        
        // Complete task once
        ts::next_tx(&mut scenario, USER1);
        {
            let mut task = ts::take_from_sender<Task>(&scenario);
            let mut profile = ts::take_from_sender<UserProfile>(&scenario);
            task_manager::complete_task(&mut task, &mut profile, ts::ctx(&mut scenario));
            ts::return_to_sender(&scenario, task);
            ts::return_to_sender(&scenario, profile);
        };
        
        // Try to complete again (should fail)
        ts::next_tx(&mut scenario, USER1);
        {
            let mut task = ts::take_from_sender<Task>(&scenario);
            let mut profile = ts::take_from_sender<UserProfile>(&scenario);
            task_manager::complete_task(&mut task, &mut profile, ts::ctx(&mut scenario));
            ts::return_to_sender(&scenario, task);
            ts::return_to_sender(&scenario, profile);
        };
        
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = 4)]
    fun test_complete_assigned_task_by_wrong_user() {
        let mut scenario = setup_test();
        
        // Create profiles for both users
        ts::next_tx(&mut scenario, USER1);
        {
            task_manager::create_user_profile(ts::ctx(&mut scenario));
        };
        
        ts::next_tx(&mut scenario, USER2);
        {
            task_manager::create_user_profile(ts::ctx(&mut scenario));
        };
        
        // USER1 creates and assigns task to USER2
        ts::next_tx(&mut scenario, USER1);
        {
            let title = string::utf8(b"Task");
            let description = string::utf8(b"Description");
            task_manager::create_task(title, description, 50, ts::ctx(&mut scenario));
        };
        
        ts::next_tx(&mut scenario, USER1);
        {
            let mut task = ts::take_from_sender<Task>(&scenario);
            task_manager::assign_task(&mut task, USER2, ts::ctx(&mut scenario));
            ts::return_to_sender(&scenario, task);
        };
        
        // USER1 tries to complete task assigned to USER2 (should fail)
        ts::next_tx(&mut scenario, USER1);
        {
            let mut task = ts::take_from_sender<Task>(&scenario);
            let mut profile = ts::take_from_sender<UserProfile>(&scenario);
            task_manager::complete_task(&mut task, &mut profile, ts::ctx(&mut scenario));
            ts::return_to_sender(&scenario, task);
            ts::return_to_sender(&scenario, profile);
        };
        
        ts::end(scenario);
    }
}